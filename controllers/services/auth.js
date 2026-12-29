const crypto=require('node:crypto');
function hash(password){const salt=crypto.randomBytes(16).toString('hex');return salt+':'+crypto.scryptSync(password,salt,64).toString('hex')}
function verify(password,stored){if(typeof stored!=='string'||typeof password!=='string')return false;try{const [salt,h]=stored.split(':');const a=crypto.scryptSync(password,salt,64),b=Buffer.from(h,'hex');return a.length===b.length&&crypto.timingSafeEqual(a,b)}catch{return false}}
module.exports={hash,verify};
