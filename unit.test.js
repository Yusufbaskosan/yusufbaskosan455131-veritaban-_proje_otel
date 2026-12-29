const test=require('node:test'),assert=require('node:assert/strict');
const {hash,verify}=require('../backend/services/auth');
const {range,int,date}=require('../backend/services/validation');
test('şifre tuzlu olarak hashlenir ve doğru şifre doğrulanır',()=>{const h=hash('Otel12345!');assert.notEqual(h,'Otel12345!');assert.notEqual(h,hash('Otel12345!'));assert.equal(verify('Otel12345!',h),true);assert.equal(verify('wrong',h),false)});
test('tarih aralığı; aynı gün, ters tarih, geçersiz tarih reddedilir',()=>{assert.deepEqual(range({Giris:'2026-12-29',Cikis:'2026-12-30'}),{Giris:'2026-12-29',Cikis:'2026-12-30'});assert.throws(()=>range({Giris:'2026-12-29',Cikis:'2026-12-29'}));assert.throws(()=>date('2026-02-30','Tarih'));assert.throws(()=>range({Giris:'2026-12-29',Cikis:'2026-12-28'}))});
test('ID ve adet pozitif tamsayı',()=>{assert.equal(int('2','ID'),2);for(const n of [0,-1,'abc',1.2,null])assert.throws(()=>int(n,'ID'))});
test('ödeme tutarı hassasiyeti ve zorunluluğu',()=>{const {amount}=require('../backend/services/validation');assert.equal(amount('123.45'),123.45);assert.equal(amount(0),0);for (const v of ['',null,undefined,-2,12.345,'abc'])assert.throws(()=>amount(v))});
