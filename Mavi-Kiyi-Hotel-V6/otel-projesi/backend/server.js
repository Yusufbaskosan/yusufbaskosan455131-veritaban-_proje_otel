require('dotenv').config();
const express=require('express'),path=require('node:path'),{db}=require('./config');
const app=express();
app.disable('x-powered-by');
app.use('/api',(req,res,next)=>{res.set('Cache-Control','no-store');next()});
if(!process.env.JWT_SECRET||process.env.JWT_SECRET.length<32){console.error('JWT_SECRET en az 32 karakter olmalı. .env dosyasını oluşturun.');process.exit(1)}
app.use((req,res,next)=>{res.set('X-Content-Type-Options','nosniff');res.set('Referrer-Policy','no-referrer');res.set('X-Frame-Options','DENY');next()});
app.use(express.json({limit:'64kb'}));
app.use('/api',require('./controllers/api'));
app.use('/api',(req,res)=>res.status(404).json({error:'API bulunamadı.'}));
app.use(express.static(path.join(__dirname,'../frontend')));
app.use((err,req,res,next)=>{
 if(err.status)return res.status(err.status).json({error:err.message});
 const n=err.number??err.originalError?.info?.number;
 if(n>=50000&&n<51000)return res.status(409).json({error:err.message});
 if([2601,2627,547,1205].includes(n))return res.status(409).json({error:'Kayıt çakışması, kısıt ihlali veya ilişkili kayıt var. Bilgileri kontrol edin.'});
 if([245,241,8114,8115,8152,2628,289].includes(n))return res.status(400).json({error:'Geçersiz alan değeri.'});
 console.error(err);res.status(500).json({error:'Sunucu/veritabanı hatası. Terminali kontrol edin.'});
});
// Süresi geçmiş satırlar anında sorgudan çıkar. Bu görev yalnızca fiziksel temizlik içindir.
const cleanup=setInterval(async()=>{try{const pool=await db();await pool.request().query('DELETE TOP (500) FROM dbo.OdaSecim WHERE BitisUTC<=SYSUTCDATETIME()')}catch(e){console.error('Seçim temizliği:',e.message)}},60000);
cleanup.unref();
db().then(()=>app.listen(Number(process.env.PORT||3000),'127.0.0.1',()=>console.log('Otel sistemi: http://localhost:'+(process.env.PORT||3000)))).catch(e=>{console.error('MSSQL bağlantısı kurulamadı:',e.message);process.exit(1)});
