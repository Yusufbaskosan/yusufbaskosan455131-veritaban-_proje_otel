const jwt=require('jsonwebtoken');
function auth(...roles){return (req,res,next)=>{try{const token=req.headers.authorization?.split(' ');if(token?.[0]!=='Bearer')return res.status(401).json({error:'Giriş yapınız.'});req.user=jwt.verify(token[1],process.env.JWT_SECRET,{algorithms:['HS256']});if(roles.length&&!roles.includes(req.user.Rol))return res.status(403).json({error:'Bu işlem için yetkiniz yok.'});next()}catch{return res.status(401).json({error:'Oturum geçersiz veya süresi dolmuş.'})}}}
module.exports=auth;
