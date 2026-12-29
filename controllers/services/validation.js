class AppError extends Error{constructor(status,message){super(message);this.status=status}}
function int(v,name){const n=Number(v);if(!Number.isInteger(n)||n<1||n>2147483647)throw new AppError(400,name+' pozitif tam sayı olmalı.');return n}
function date(v,name){if(typeof v!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(v)||Number.isNaN(Date.parse(v))||new Date(v).toISOString().slice(0,10)!==v)throw new AppError(400,name+' YYYY-MM-DD biçiminde olmalı.');return v}
function range(b){const Giris=date(b.Giris,'Giriş'),Cikis=date(b.Cikis,'Çıkış');if(Giris>=Cikis||(Date.parse(Cikis)-Date.parse(Giris))/86400000>365)throw new AppError(400,'Tarih aralığı 1–365 gece olmalı.');return {Giris,Cikis}}
function str(v,name,max=100){if(typeof v!=='string'||!v.trim()||v.length>max)throw new AppError(400,name+' geçersiz.');return v.trim()}
function amount(v){if(v===undefined||v===null||v==='')throw new AppError(400,'Tahsil edilen tutarı giriniz.');const n=Number(v);if(!Number.isFinite(n)||n<0||n>9999999999.99||Math.abs(n*100-Math.round(n*100))>0.0001)throw new AppError(400,'Geçerli bir ödeme tutarı giriniz.');return Math.round(n*100)/100}
module.exports={AppError,int,date,range,str,amount};
