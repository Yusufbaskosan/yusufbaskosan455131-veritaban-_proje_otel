require('dotenv').config();
const sql=require('mssql');
const config={server:process.env.DB_SERVER||'localhost',database:process.env.DB_DATABASE||'OtelDB',user:process.env.DB_USER,password:process.env.DB_PASSWORD,options:{encrypt:process.env.DB_ENCRYPT==='true',trustServerCertificate:process.env.DB_TRUST_CERT!=='false'},pool:{max:10,min:0,idleTimeoutMillis:30000}};
if(process.env.DB_INSTANCE)config.options.instanceName=process.env.DB_INSTANCE;else config.port=Number(process.env.DB_PORT||1433);
let pool;
async function db(){if(!pool){pool=new sql.ConnectionPool(config);pool.on('error',e=>console.error('DB:',e.message));try{await pool.connect()}catch(e){pool=null;throw e}}return pool;}
module.exports={db,sql};
