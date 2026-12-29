'use strict';
// Otel içi tanıtımlar. Ücret veya indirim iddiası olmadan oda aramasına bağlanır.
const campaigns=[
 {photo:'hotel',tag:'MAVİ KIYI HOTEL',title:'Denizin kıyısında,<br>kendinize bir mola.',desc:'Tarihlerinizi seçin, odanızı bulun.'},
 {photo:'suite',tag:'SUİT • AİLE KAÇAMAĞI',title:'Birlikte daha<br>çok alan.',desc:'Ailenizle dinlenmek için suit odaları keşfedin.'},
 {photo:'deluxe',tag:'DELUXE • KONAKLAMA',title:'Sabahın ilk ışığı,<br>size ait bir köşe.',desc:'Geniş Deluxe odalarda güne yavaş başlayın.'},
 {photo:'standard',tag:'STANDART • İKİ KİŞİLİK',title:'Kısa bir tatil,<br>uzun bir hatıra.',desc:'İki kişilik bir mola için standart odalara bakın.'}
];
function startPromos(form){
 const root=document.querySelector('.booking-hero'),photo=root.querySelector('.hero-picture'),heading=root.querySelector('h1'),tag=root.querySelector('.hero-location'),desc=root.querySelector('.booking-hero-content>p:last-child');
 const nav=document.createElement('div');nav.className='slide-tools';
 nav.innerHTML='<button type="button" aria-label="Önceki tanıtım">‹</button><button type="button">Duraklat</button><button type="button" aria-label="Sonraki tanıtım">›</button>';
 root.append(nav);let index=0,paused=matchMedia('(prefers-reduced-motion: reduce)').matches;
 const [prev,pause,next]=nav.children;
 function update(){const c=campaigns[index];photo.className='photo hero-picture '+c.photo+'-photo';photo.setAttribute('aria-label',c.tag);tag.textContent=c.tag;heading.innerHTML=c.title;desc.textContent=c.desc;root.dataset.paused=String(paused);pause.textContent=paused?'Oynat':'Duraklat'}
 function advance(n){index=(index+n+campaigns.length)%campaigns.length;update()}
 prev.onclick=()=>advance(-1);next.onclick=()=>advance(1);pause.onclick=()=>{paused=!paused;update()};update();
 const timer=setInterval(()=>{if(!root.isConnected){clearInterval(timer);return}if(!paused&&!document.hidden&&root.offsetWidth&&!root.matches(':hover,:focus-within'))advance(1)},8000);
}
function inlinePromos(container,types){
 const cards=[...container.querySelectorAll('.premium-room')];
 if(cards.length<2||!types.length)return;
 const offset=Math.floor(Date.now()/25000);
 const slots=cards.length>7?[1,6,13]:[0];
 slots.forEach((place,i)=>{
  if(place>=cards.length)return;
  let cursor=offset+i;
  const item=document.createElement('aside');item.className='sea-offer offer-'+i;
  function paint(){
  const t=types[cursor%types.length],c=campaigns.find(x=>x.photo===roomPhoto(t.TipAdi));
  item.innerHTML='<div class="photo '+c.photo+'-photo"></div><div><small>OTELDEN ÖNERİ</small><h3>'+esc(t.TipAdi)+' odaları keşfedin</h3><p>'+esc(t.Aciklama||c.desc)+'</p></div><button type="button">Odaları gör →</button>';
  item.querySelector('button').onclick=()=>{const f=document.getElementById('search');f.elements.OdaTipiID.value=t.OdaTipiID;f.requestSubmit();document.getElementById('availability').scrollIntoView({behavior:'smooth'})};
  }
  paint();cards[place].after(item);
  if(types.length<2||matchMedia('(prefers-reduced-motion: reduce)').matches)return;
  const timer=setInterval(()=>{
   if(!item.isConnected){clearInterval(timer);return}
   if(!document.hidden&&item.offsetWidth&&!item.matches(':hover,:focus-within')&&container.closest('.guest-shell')?.querySelector('.booking-hero')?.dataset.paused==='false'){cursor++;paint()}
  },25000+i*4000);
 });
}
function starLine(n,label){
 const v=Number(n),precise=v.toLocaleString('tr-TR',{minimumFractionDigits:1,maximumFractionDigits:1});
 return '<span class="score-line"><span>'+esc(label)+'</span><span class="sky-stars" aria-hidden="true"><span style="width:'+Math.min(100,Math.max(0,v*20))+'%">★★★★★</span>★★★★★</span><b>'+precise+'</b></span>';
}
let scores=[];
async function readRatings(){scores=await api('/kategoriler/puanlar')}
function ratingsHTML(r){
 const s=scores.find(x=>x.OdaTipiID===r.OdaTipiID);
 return '<button type="button" class="rating-open" data-reviews="'+r.OdaTipiID+'">'+(s?.Adet?starLine(s.Hizmet,'Hizmet')+starLine(s.Temizlik,'Temizlik')+'<small>'+s.Adet+' kategori yorumu'+(s.OrnekSayisi?' · örnekler dahil':'')+' →</small>':'Kategori yorumlarını aç →')+'</button>';
}
async function readComments(id){
 const s=scores.find(x=>String(x.OdaTipiID)===String(id));const list=await api('/kategoriler/'+id+'/yorumlar');
 const dialog=document.createElement('dialog');dialog.className='modal comments-modal';
 dialog.innerHTML='<div class="modal-head"><h2>'+esc(s?.TipAdi)+' · Oda yorumları</h2><button class="secondary small" data-close>Kapat</button></div>'+
 (list.length?list.map(x=>'<article class="coast-comment"><small>'+ (x.Ornek?'Örnek yorum':'Konaklama sonrası yorum')+' · '+esc(day(x.Tarih))+'</small><p>'+esc(x.Metin)+'</p>'+starLine(x.Hizmet,'Hizmet')+starLine(x.Temizlik,'Temizlik')+'</article>').join(''):'<p>Bu kategoriye henüz yorum yazılmadı.</p>');
 document.body.append(dialog);dialog.querySelector('[data-close]').onclick=()=>dialog.close();dialog.onclose=()=>dialog.remove();dialog.showModal()
}
function addReview(row){
 const stars=name=>'<fieldset class="score-picker"><legend>'+name+'</legend>'+[1,2,3,4,5].map(x=>'<label><input required type="radio" name="'+name+'" value="'+x+'" aria-label="'+name+' '+x+' yıldız"><span aria-hidden="true">★</span></label>').join('')+'</fieldset>';
 const dialog=openDialog(escTitle(row.TipAdi)+' odanızı değerlendirin',stars('Hizmet')+stars('Temizlik')+'<label>Oda kategorisiyle ilgili yorumunuz<textarea name="Metin" rows="4" maxlength="600" placeholder="Konaklamanız nasıldı?" required></textarea></label><p class="muted">Adınız gösterilmez. Lütfen kişisel bilgi yazmayın.</p>',async b=>{
  await api('/yorumlar','POST',{...b,RezervasyonID:row.RezervasyonID});return async()=>{notice('Yorumunuz yayımlandı. Teşekkürler!');await Promise.all([readRatings(),bookings()]);document.getElementById('roomSort')?.dispatchEvent(new Event('change'))}
 },'Yorumu yayımla');
 dialog.querySelectorAll('.score-picker input').forEach(input=>input.onchange=()=>input.closest('fieldset').querySelectorAll('label').forEach((l,i)=>l.classList.toggle('lit',i<Number(input.value))));
 function escTitle(x){return String(x||'')}
}
