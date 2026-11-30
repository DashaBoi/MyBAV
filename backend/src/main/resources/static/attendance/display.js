'use strict';
const params=new URLSearchParams(location.hash.slice(1));
const sessionId=params.get('sessionId');
const token=params.get('token');
const qrSlot=document.getElementById('qr');
const codeBlock=document.getElementById('code-block');
const statusText=document.getElementById('status');
const retry=document.getElementById('retry');
let busy=false,stopped=false,lastPayload='';
function unavailable(message,permanent=false){
  qrSlot.replaceChildren();codeBlock.hidden=true;lastPayload='';
  document.getElementById('qr-label').textContent='Không thể quét QR';
  statusText.textContent=message;retry.hidden=permanent;stopped=permanent;
}
async function refresh(){
  if(busy||stopped||document.hidden)return;
  if(!sessionId||!token){unavailable('Liên kết thiếu thông tin phiên. Hãy sao chép đầy đủ link từ MyBAV.',true);return;}
  busy=true;
  try{
    const response=await fetch('/api/attendance/display',{
      method:'POST',headers:{'Content-Type':'application/json','Accept':'application/json'},
      body:JSON.stringify({sessionId,token}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(20000)
    });
    const data=await response.json();
    if(!response.ok){
      const known=[400,404,409].includes(response.status);
      unavailable(known&&typeof data.message==='string'?data.message:'Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.',[400,404,409].includes(response.status));return;
    }
    document.getElementById('course').textContent=data.courseName;
    document.getElementById('section').textContent=data.courseCode+' · '+data.sectionCode;
    const date=data.date.split('-').reverse().join('/');
    document.getElementById('lesson').textContent=date+' · Ca '+data.shift+' · '+data.room;
    document.getElementById('code').textContent=data.code.slice(0,3)+' '+data.code.slice(3);
    codeBlock.hidden=false;
    const opened=new Date(data.openedAt).toLocaleTimeString('vi-VN',{timeZone:'Asia/Ho_Chi_Minh',hour:'2-digit',minute:'2-digit'});
    statusText.textContent=data.checkedIn+'/'+data.total+' đã điểm danh · Mở lúc '+opened;
    document.getElementById('qr-label').textContent='Quét QR để điểm danh';
    retry.hidden=true;
    if(lastPayload!==data.qrPayload){
      qrSlot.replaceChildren();
      // Four-module quiet zone around the generated image, inside a white card.
      const width=Math.min(300,Math.max(180,qrSlot.clientWidth-32));
      new QRCode(qrSlot,{text:data.qrPayload,width,height:width,colorDark:'#0b0f6c',colorLight:'#ffffff',correctLevel:QRCode.CorrectLevel.M});
      lastPayload=data.qrPayload;
    }
  }catch(_){unavailable('Hiện tại hệ thống có lỗi. Vui lòng thử lại sau.');}
  finally{busy=false;}
}
retry.addEventListener('click',()=>{stopped=false;refresh();});
document.addEventListener('visibilitychange',()=>{if(!document.hidden)refresh();});
setInterval(refresh,8000);refresh();
