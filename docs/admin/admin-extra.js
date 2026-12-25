"use strict";
/* Afzal Academy Admin — Papers, Calendar, Syllabus, Reports, Backup, WhatsApp */
var existingPapers=[], existingQuestions={}, existingLoaded=false;
var currentPaper=null; /* {mode:'custom'|'correction', id, originalTitle, questions:[{q,options,answer,detail}]} */
var calendarData=null, syllabusList=[], syllabusCorrections=null, reportsData=null;
var DRAFT_KEY="afzal_academy_paper_draft";

function norm(s){return String(s||"").toLowerCase().replace(/[^\p{L}\p{N}]+/gu," ").trim();}
function slug(s){return norm(s).replace(/\s+/g,"-").slice(0,60)||"paper";}
function today(){return new Date().toISOString().slice(0,10);}

function ghGetJson(path,fallback){
  return gh("/contents/"+path).then(function(r){
    if(r.status===404)return fallback;
    if(!r.ok)throw new Error("load"+r.status);
    return r.json();
  }).then(function(d){
    if(d===fallback)return fallback;
    return JSON.parse(decodeURIComponent(escape(atob(d.content.replace(/\n/g,"")))));
  });
}
function ghPutJson(path,obj,message){
  var content=btoa(unescape(encodeURIComponent(JSON.stringify(obj,null,1))));
  return gh("/contents/"+path).then(function(r){return r.status===404?null:r.json();})
  .then(function(cur){
    var body={message:message,content:content};
    if(cur&&cur.sha)body.sha=cur.sha;
    return gh("/contents/"+path,{method:"PUT",headers:{"Content-Type":"application/json"},body:JSON.stringify(body)});
  }).then(function(r){if(!r.ok)throw new Error("save"+r.status+" "+path);});
}
function publishFiles(files,msgId,progId,doneText){
  if(busy)return Promise.resolve(false);busy=true;
  $(progId).style.display="block";
  msg(msgId,"Publish ho raha hai… repo mein save, phir R2 upload. Page band na karein.","info");
  var chain=Promise.resolve();
  files.forEach(function(f){chain=chain.then(function(){return ghPutJson(f.path,f.obj,f.message||"Admin panel update");});});
  return chain.then(dispatchUpload).then(function(){
    msg(msgId,"Save ho gaya — R2 upload chal raha hai…","info");
    return pollUpload(msgId,progId);
  }).then(function(ok){
    if(ok)msg(msgId,"✅ "+doneText+" R2 par live ho gaya.","ok");
    return ok;
  }).catch(function(e){
    $(progId).style.display="none";
    msg(msgId,"Masla ho gaya ("+e.message+"). Token permission check karein: Contents + Actions Read/write.","err");
    return false;
  }).finally(function(){busy=false;});
}

/* ---------- Existing papers search ---------- */
function loadExistingPapers(){
  if(existingLoaded)return Promise.resolve();
  msg("paperMsg","Purane papers load ho rahe hain… (pehli dafa thoda time lagega)","info");
  return fetchPackRaw("papers.json.gz").then(function(r){
    if(!r.ok)throw new Error(r.status);
    var stream=r.body.pipeThrough(new DecompressionStream("gzip"));
    return new Response(stream).json();
  }).then(function(d){
    existingPapers=d.sets||[];
    (d.questions||[]).forEach(function(q){existingQuestions[q.i]=q;});
    existingLoaded=true;
    msg("paperMsg","✅ "+existingPapers.length+" purane papers mil gaye. Upar search karein.","ok");
    searchPapers();
  }).catch(function(e){msg("paperMsg","Papers load nahi hue ("+e.message+") — internet check karein.","err");});
}
function searchPapers(){
  var q=norm($("paperSearch").value);
  var list=existingPapers.filter(function(p){
    if(!q)return true;
    return norm(p.titleEn+" "+(p.postTitle||"")+" "+(p.service||"")+" "+(p.year||"")+" "+(p.departmentId||"")).indexOf(q)>-1;
  }).slice(0,30);
  var st=$("stPapers");if(st&&existingLoaded)st.textContent=existingPapers.length;
  $("paperResults").innerHTML=list.map(function(p){
    var total=p.q?p.q.length:0,withInfo=0;
    (p.q||[]).forEach(function(qid){var q=existingQuestions[qid];
      if(q&&q.info&&q.info.length)withInfo++;});
    var quality=total?Math.round(withInfo/total*100):0;
    return '<div class="paper-row'+(p.id===selectedPaperId?" selected":"")+'" onclick="openExistingPaper(\''+esc(p.id)+'\')" title="'+esc(p.service||"")+' · '+esc(p.postTitle||"")+'">'
      +'<span>'+esc(p.titleEn)+'</span><span>'+esc(p.year||"—")+'</span>'
      +'<span>'+total+'</span><span class="quality">'+quality+'%</span></div>';
  }).join("")||'<p class="sub">Koi paper nahi mila. Naam badal kar search karein.</p>';
}
function openExistingPaper(id){
  var p=existingPapers.find(function(x){return x.id===id;});if(!p)return;
  selectedPaperId=id;searchPapers();
  currentPaper={mode:"correction",id:p.id,originalTitle:p.titleEn,
    questions:(p.q||[]).map(function(qid){
      var q=existingQuestions[qid]||{q:"",o:["","","",""],a:0,info:[]};
      return {q:q.q||"",options:(q.o||[]).concat(["","","",""]).slice(0,4),
        answer:typeof q.a==="number"?q.a:0,detail:(q.info||[]).join("\n")};
    })};
  $("pTitleEn").value=p.titleEn||"";$("pTitleUr").value=p.titleUr||"";
  $("pPost").value=p.postTitle||"";$("pDept").value=p.departmentId||"";
  $("pService").value=p.service||"";$("pYear").value=p.year||"";$("pDate").value=p.date||"";
  $("paperMode").innerHTML="🟡 <b>Correction mode:</b> ye purana paper hai. Original waisa hi rahega, aapki corrections alag file mein jayengi aur app corrected version dikhayegi (app support next build mein).";
  showEditor();renderQuestions();
}
function newCustomPaper(){
  selectedPaperId=null;if(existingLoaded)searchPapers();
  currentPaper={mode:"custom",id:null,originalTitle:null,questions:[]};
  ["pTitleEn","pTitleUr","pPost","pDept","pService","pYear","pDate"].forEach(function(i){$(i).value="";});
  $("paperMode").innerHTML="🟢 <b>Naya paper:</b> khud search karke paper yahan add karein.";
  showEditor();addQuestion();
}
var selectedPaperId=null;
function showEditor(){
  if(typeof showTab==="function")showTab("papers");
  $("paperEditor").classList.remove("hidden");
  var empty=$("editorEmpty");if(empty)empty.classList.add("hidden");
  if(window.innerWidth<900)$("paperEditor").scrollIntoView({behavior:"smooth"});
}

/* ---------- Question editor ---------- */
function renderQuestions(){
  if(!currentPaper)return;
  var dupes=findDuplicates();
  $("questionList").innerHTML=currentPaper.questions.map(function(q,i){
    var opts=q.options.map(function(o,j){
      return '<div class="row opt-row'+(q.answer===j?" correct":"")+'" style="align-items:center;margin-top:6px">'
        +'<button type="button" class="btn '+(q.answer===j?"btn-mint":"btn-light")+'" style="flex:0 0 58px" title="Sahi jawab mark karein" onclick="markAnswer('+i+','+j+')">'+("ABCD"[j])+(q.answer===j?" ✓":"")+'</button>'
        +'<input value="'+esc(o)+'" placeholder="Option '+("ABCD"[j])+'" oninput="updQ('+i+',\'opt'+j+'\',this.value)"></div>';
    }).join("");
    return '<div class="pin"><h3>Sawal '+(i+1)+' · سوال '+(i+1)
      +(dupes[i]?' <span class="badge exp">⚠️ Duplicate lagta hai</span>':'')+'</h3>'
      +'<textarea rows="2" placeholder="Sawal likhein…" oninput="updQ('+i+',\'q\',this.value)">'+esc(q.q)+'</textarea>'
      +opts
      +'<label>Tafseel / Detail <span class="ur">· تفصیل (اختیاری)</span></label>'
      +'<textarea rows="2" placeholder="Jawab ki wazahat…" oninput="updQ('+i+',\'detail\',this.value)">'+esc(q.detail)+'</textarea>'
      +'<div class="pin-actions">'
      +'<button class="btn btn-light" onclick="moveQ('+i+',-1)">⬆️ Upar</button>'
      +'<button class="btn btn-light" onclick="moveQ('+i+',1)">⬇️ Neeche</button>'
      +'<button class="btn btn-red" onclick="deleteQ('+i+')">🗑️ Delete</button></div></div>';
  }).join("");
  qualityScore();saveDraft();
}
function updQ(i,field,val){
  var q=currentPaper.questions[i];
  if(field==="q")q.q=val;else if(field==="detail")q.detail=val;
  else q.options[parseInt(field.slice(3),10)]=val;
  saveDraft();qualityScore();
}
function markAnswer(i,j){currentPaper.questions[i].answer=j;renderQuestions();}
function addQuestion(){
  if(!currentPaper)newCustomPaper();
  currentPaper.questions.push({q:"",options:["","","",""],answer:0,detail:""});
  renderQuestions();
}
function deleteQ(i){
  if(!confirm("Sawal "+(i+1)+" delete kar dein?"))return;
  currentPaper.questions.splice(i,1);renderQuestions();
}
function moveQ(i,dir){
  var j=i+dir;if(j<0||j>=currentPaper.questions.length)return;
  var t=currentPaper.questions[i];currentPaper.questions[i]=currentPaper.questions[j];
  currentPaper.questions[j]=t;renderQuestions();
}
function findDuplicates(){
  var seen={},dupes={};
  if(!currentPaper)return dupes;
  currentPaper.questions.forEach(function(q,i){
    var n=norm(q.q);if(!n)return;
    if(seen[n]!==undefined){dupes[i]=true;dupes[seen[n]]=true;}
    else seen[n]=i;
  });
  return dupes;
}
function checkExistingDuplicates(){
  if(!existingLoaded){msg("paperMsg","Pehle purane papers load karein, phir duplicate check hoga.","info");return;}
  var existing={};
  Object.keys(existingQuestions).forEach(function(k){existing[norm(existingQuestions[k].q)]=true;});
  var hits=[];
  currentPaper.questions.forEach(function(q,i){if(q.q&&existing[norm(q.q)])hits.push(i+1);});
  msg("paperMsg",hits.length?("⚠️ Ye sawal pehle se app mein hain: "+hits.join(", ")+". Dated paper mein repeat sawal theek ho sakta hai, lekin check kar lein.")
    :"✅ Koi sawal purane data se duplicate nahi mila.","info");
}
function qualityScore(){
  if(!currentPaper||!currentPaper.questions.length){$("qualityBox").textContent="";return;}
  var total=currentPaper.questions.length,withDetail=0,incomplete=0;
  currentPaper.questions.forEach(function(q){
    if(q.detail&&q.detail.trim())withDetail++;
    if(!q.q.trim()||q.options.some(function(o){return !o.trim();}))incomplete++;
  });
  var pct=Math.round(withDetail/total*100);
  $("qualityBox").innerHTML="📊 <b>Paper quality:</b> "+total+" sawal · Tafseel "+pct+"% ("+withDetail+"/"+total+") · "
    +(incomplete?("⚠️ "+incomplete+" sawal adhoore hain"):"✅ Sab sawal mukammal hain");
}
function saveDraft(){
  if(!currentPaper)return;
  try{localStorage.setItem(DRAFT_KEY,JSON.stringify({paper:currentPaper,
    meta:{titleEn:$("pTitleEn").value,titleUr:$("pTitleUr").value,post:$("pPost").value,
      dept:$("pDept").value,service:$("pService").value,year:$("pYear").value,date:$("pDate").value}}));}catch(e){}
}
function loadDraft(){
  try{
    var d=JSON.parse(localStorage.getItem(DRAFT_KEY)||"null");
    if(!d||!d.paper)return;
    if(!confirm("Pehla adhoora draft mila hai. Wapas kholein?"))return;
    currentPaper=d.paper;
    $("pTitleEn").value=d.meta.titleEn||"";$("pTitleUr").value=d.meta.titleUr||"";
    $("pPost").value=d.meta.post||"";$("pDept").value=d.meta.dept||"";
    $("pService").value=d.meta.service||"";$("pYear").value=d.meta.year||"";$("pDate").value=d.meta.date||"";
    $("paperMode").textContent="📝 Draft wapas khul gaya hai.";
    showEditor();renderQuestions();
  }catch(e){}
}

/* ---------- Paste import + answer key ---------- */
function pasteImport(){
  var text=$("pasteBox").value.trim();
  if(!text){msg("paperMsg","Pehle sawal paste karein.","err");return;}
  if(!currentPaper)newCustomPaper();
  var blocks=text.split(/\n\s*\n/),added=0;
  blocks.forEach(function(block){
    var lines=block.split("\n").map(function(l){return l.trim();}).filter(Boolean);
    if(!lines.length)return;
    var q={q:"",options:["","","",""],answer:0,detail:""},qLines=[];
    lines.forEach(function(line){
      var m=line.match(/^([A-Da-d])[\).:\-]\s*(.+)/);
      var ans=line.match(/^(?:ans(?:wer)?|جواب)\s*[:\-]?\s*([A-Da-d])/i);
      var det=line.match(/^(?:detail|tafseel|تفصیل)\s*[:\-]\s*(.+)/i);
      if(ans)q.answer="ABCD".indexOf(ans[1].toUpperCase());
      else if(det)q.detail=det[1];
      else if(m)q.options["ABCD".indexOf(m[1].toUpperCase())]=m[2];
      else qLines.push(line.replace(/^\d+[\).:\-]\s*/,""));
    });
    q.q=qLines.join(" ");
    if(q.q){currentPaper.questions=currentPaper.questions.filter(function(x){return x.q||x.options.some(Boolean);});
      currentPaper.questions.push(q);added++;}
  });
  renderQuestions();
  msg("paperMsg","✅ "+added+" sawal import ho gaye. Har sawal check karke sahi jawab mark karein, phir publish karein.","ok");
}
function answerKeyImport(){
  var text=$("answerKeyBox").value.trim();
  if(!currentPaper||!text){msg("paperMsg","Pehle paper kholein aur answer key paste karein (maslan 1-B 2-C 3-A).","err");return;}
  var pairs=text.match(/(\d+)\s*[\-\).:]\s*([A-Da-d])/g)||[],done=0;
  pairs.forEach(function(p){
    var m=p.match(/(\d+)\s*[\-\).:]\s*([A-Da-d])/);
    var idx=parseInt(m[1],10)-1;
    if(currentPaper.questions[idx]){currentPaper.questions[idx].answer="ABCD".indexOf(m[2].toUpperCase());done++;}
  });
  renderQuestions();
  msg("paperMsg","✅ "+done+" jawab mark ho gaye.","ok");
}

/* ---------- Publish paper / correction ---------- */
function paperMeta(){
  return {titleEn:$("pTitleEn").value.trim(),titleUr:$("pTitleUr").value.trim(),
    post:$("pPost").value.trim(),department:$("pDept").value.trim(),
    service:$("pService").value.trim(),year:parseInt($("pYear").value,10)||null,
    date:$("pDate").value||null};
}
function publishPaper(){
  if(!currentPaper){msg("paperMsg","Pehle paper kholein ya naya banayein.","err");return;}
  var meta=paperMeta();
  if(!meta.titleEn){msg("paperMsg","Paper ka title (English) lazmi hai.","err");return;}
  var incomplete=currentPaper.questions.filter(function(q){
    return !q.q.trim()||q.options.some(function(o){return !o.trim();});}).length;
  if(!currentPaper.questions.length||incomplete){
    msg("paperMsg","⚠️ "+incomplete+" sawal adhoore hain — pehle mukammal karein, phir publish hoga.","err");return;}
  if(currentPaper.mode==="custom"){
    var id=currentPaper.id||("custom-"+slug(meta.titleEn)+"-"+Date.now().toString(36));
    currentPaper.id=id;
    var paper=Object.assign({id:id,source:"custom",updated:today(),
      questions:currentPaper.questions},meta);
    ghGetJson("docs/packs/custom-papers/index.json",{version:1,papers:[]}).then(function(index){
      index.version=1;index.updated=today();
      index.papers=(index.papers||[]).filter(function(p){return p.id!==id;});
      index.papers.push(Object.assign({id:id,questionCount:paper.questions.length,
        file:"packs/custom-papers/"+id+".json"},meta));
      return publishFiles([
        {path:"docs/packs/custom-papers/"+id+".json",obj:paper,message:"Admin: add paper "+meta.titleEn},
        {path:"docs/packs/custom-papers/index.json",obj:index,message:"Admin: update custom papers index"}
      ],"paperMsg","paperProgress","Paper publish ho gaya.");
    }).then(function(ok){if(ok){localStorage.removeItem(DRAFT_KEY);makeCaption(meta);}});
  }else{
    ghGetJson("docs/packs/corrections.json",{version:1,corrections:[]}).then(function(data){
      data.version=1;data.updated=today();
      data.corrections=(data.corrections||[]).filter(function(c){return c.paperId!==currentPaper.id;});
      data.corrections.push({paperId:currentPaper.id,originalTitle:currentPaper.originalTitle,
        fields:meta,questions:currentPaper.questions,updated:today()});
      return publishFiles([{path:"docs/packs/corrections.json",obj:data,
        message:"Admin: correct paper "+currentPaper.id}],
        "paperMsg","paperProgress","Corrections publish ho gayi (original paper waisa hi hai).");
    }).then(function(ok){if(ok)localStorage.removeItem(DRAFT_KEY);});
  }
}

/* ---------- WhatsApp caption ---------- */
function makeCaption(meta){
  meta=meta||paperMeta();
  var lines=["📚 *"+meta.titleEn+"*"];
  if(meta.post)lines.push("Post: "+meta.post);
  if(meta.service||meta.year)lines.push([meta.service,meta.year].filter(Boolean).join(" · "));
  lines.push("Poora paper Afzal Academy app mein practice karein 👇");
  lines.push("[APP LINK YAHAN LAGAYEIN]");
  if($("captionFooter").checked){
    lines.push("","آن لائن ایپلائی کے لئے رابطہ کریں","03161185662","یا تشریف لائیں",
      "افضل ای سروسز","کوٹ دولت زئی بٹگرام نھر نزد نادرا گڑھی کپورہ مردان");
  }
  $("captionBox").value=lines.join("\n");
  $("captionCard").classList.remove("hidden");
}
function copyCaption(){
  $("captionBox").select();
  navigator.clipboard.writeText($("captionBox").value).then(function(){
    msg("captionMsg","✅ Caption copy ho gaya. WhatsApp mein paste kar dein.","ok");
  }).catch(function(){document.execCommand("copy");
    msg("captionMsg","✅ Caption copy ho gaya.","ok");});
}

/* ---------- Calendar ---------- */
function loadCalendar(){
  ghGetJson("docs/packs/calendar.json",{version:1,events:[]}).then(function(d){
    calendarData=d;renderCalendar();
  }).catch(function(e){msg("calMsg","Calendar load nahi hua ("+e.message+").","err");});
}
function renderCalendar(){
  var events=(calendarData.events||[]).slice().sort(function(a,b){
    return String(a.testDate||a.applyLastDate||"9999").localeCompare(String(b.testDate||b.applyLastDate||"9999"));});
  $("calList").innerHTML=events.map(function(ev){
    return '<div class="pin"><h3>'+esc(ev.titleEn)+'</h3>'
      +'<div class="small">'+esc(ev.post||"")+' · '+esc(ev.department||"")+'</div>'
      +'<div style="margin-top:6px">'
      +(ev.applyLastDate?'<span class="badge gold">Apply last: '+esc(ev.applyLastDate)+'</span>':"")
      +(ev.rollSlipDate?'<span class="badge">Roll slip: '+esc(ev.rollSlipDate)+'</span>':"")
      +(ev.testDate?'<span class="badge">Test: '+esc(ev.testDate)+'</span>':"")+'</div>'
      +'<div class="pin-actions"><button class="btn btn-red" onclick="deleteEvent(\''+esc(ev.id)+'\')">🗑️ Delete</button></div></div>';
  }).join("")||'<p class="sub">Abhi koi event nahi hai.</p>';
}
function addEvent(){
  if(!calendarData)calendarData={version:1,events:[]};
  var title=$("cTitleEn").value.trim();
  if(!title){msg("calMsg","Event ka title likhein.","err");return;}
  calendarData.events.push({id:"ev-"+Date.now().toString(36),titleEn:title,
    titleUr:$("cTitleUr").value.trim(),post:$("cPost").value.trim(),
    department:$("cDept").value.trim(),applyLastDate:$("cApply").value||null,
    rollSlipDate:$("cRoll").value||null,testDate:$("cTest").value||null,
    link:$("cLink").value.trim()||null});
  renderCalendar();
  msg("calMsg","Event add ho gaya — neeche Publish dabayein tab app tak jayega.","info");
}
function deleteEvent(id){
  calendarData.events=calendarData.events.filter(function(e){return e.id!==id;});
  renderCalendar();
}
function publishCalendar(){
  calendarData.version=1;calendarData.updated=today();
  publishFiles([{path:"docs/packs/calendar.json",obj:calendarData,message:"Admin: update calendar"}],
    "calMsg","calProgress","Calendar publish ho gaya.");
}

/* ---------- Syllabus editor ---------- */
function loadSyllabus(){
  if(syllabusList.length)return;
  fetchPackJson("syllabus.json").then(function(d){
    syllabusList=d.syllabus||[];
    msg("sylMsg","✅ "+syllabusList.length+" syllabus posts load ho gaye. Search karein.","ok");
  }).catch(function(e){msg("sylMsg","Syllabus load nahi hua ("+e.message+").","err");});
}
function searchSyllabus(){
  var q=norm($("sylSearch").value);if(!q){$("sylResults").innerHTML="";return;}
  var list=syllabusList.filter(function(s){
    return norm((s.post||"")+" "+(s.department||"")+" "+(s.year||"")).indexOf(q)>-1;
  }).slice(0,20);
  $("sylResults").innerHTML=list.map(function(s){
    return '<div class="pin"><h3>'+esc(s.post||s.titleEn||"Post")+'</h3>'
      +'<div class="small">'+esc(s.department||"")+' · '+esc(s.year||"")+'</div>'
      +'<div class="pin-actions"><button class="btn btn-light" onclick="openSyllabus(\''+esc(s.id)+'\')">✏️ Subjects / marks edit karein</button></div></div>';
  }).join("")||'<p class="sub">Koi syllabus nahi mila.</p>';
}
var currentSyllabus=null;
function openSyllabus(id){
  var s=syllabusList.find(function(x){return x.id===id;});if(!s)return;
  currentSyllabus={id:s.id,post:s.post||"",department:s.department||"",
    subjects:(s.subjects||[]).map(function(x){
      return typeof x==="string"?{name:x,marks:null}:{name:x.name||x.subject||"",marks:x.marks||x.weight||null};})};
  $("sylEditor").classList.remove("hidden");
  $("sylTitle").textContent=(s.post||"Post")+" — "+(s.department||"");
  renderSyllabusSubjects();
}
function renderSyllabusSubjects(){
  $("sylSubjects").innerHTML=currentSyllabus.subjects.map(function(s,i){
    return '<div class="row" style="margin-top:8px"><input value="'+esc(s.name)+'" placeholder="Subject" oninput="currentSyllabus.subjects['+i+'].name=this.value">'
      +'<input type="number" style="flex:0 0 110px" value="'+esc(s.marks==null?"":s.marks)+'" placeholder="Marks" oninput="currentSyllabus.subjects['+i+'].marks=this.value?parseInt(this.value,10):null">'
      +'<button class="btn btn-red" style="flex:0 0 52px" onclick="currentSyllabus.subjects.splice('+i+',1);renderSyllabusSubjects()">🗑️</button></div>';
  }).join("");
  var total=currentSyllabus.subjects.reduce(function(a,s){return a+(s.marks||0);},0);
  $("sylTotal").textContent="Total marks: "+total;
}
function publishSyllabus(){
  if(!currentSyllabus){msg("sylMsg","Pehle syllabus kholein.","err");return;}
  ghGetJson("docs/packs/syllabus-corrections.json",{version:1,corrections:[]}).then(function(data){
    data.version=1;data.updated=today();
    data.corrections=(data.corrections||[]).filter(function(c){return c.syllabusId!==currentSyllabus.id;});
    data.corrections.push({syllabusId:currentSyllabus.id,post:currentSyllabus.post,
      department:currentSyllabus.department,subjects:currentSyllabus.subjects,
      total:currentSyllabus.subjects.reduce(function(a,s){return a+(s.marks||0);},0),updated:today()});
    return publishFiles([{path:"docs/packs/syllabus-corrections.json",obj:data,
      message:"Admin: syllabus correction "+currentSyllabus.id}],
      "sylMsg","sylProgress","Syllabus correction publish ho gayi (original waisa hi hai).");
  });
}

/* ---------- Reports inbox ---------- */
function loadReports(){
  ghGetJson("docs/packs/reports.json",{version:1,reports:[]}).then(function(d){
    reportsData=d;renderReports();
  }).catch(function(e){msg("repMsg","Reports load nahi hui ("+e.message+").","err");});
}
function renderReports(){
  var list=reportsData.reports||[];
  $("repList").innerHTML=list.length?list.map(function(r,i){
    return '<div class="pin"><h3>'+esc(r.issue||"Report")+' <span class="badge '+(r.status==="resolved"?"":"exp")+'">'+esc(r.status||"open")+'</span></h3>'
      +'<div class="small">Paper: '+esc(r.paperId||"—")+' · Sawal: '+esc(r.questionIndex==null?"—":r.questionIndex+1)+' · '+esc(r.createdAt||"")+'</div>'
      +(r.questionText?'<p style="margin-top:6px">'+esc(r.questionText)+'</p>':"")
      +(r.detail?'<p class="small">'+esc(r.detail)+'</p>':"")
      +'<div class="pin-actions">'
      +(r.paperId?'<button class="btn btn-light" onclick="openReportPaper(\''+esc(r.paperId)+'\')">📄 Paper kholein</button>':"")
      +'<button class="btn btn-mint" onclick="resolveReport('+i+')">✅ Theek kar diya</button></div></div>';
  }).join(""):'<p class="sub">Abhi koi report nahi hai. App mein report button next build mein aayega — reports yahan nazar aayengi.</p>';
}
function openReportPaper(paperId){
  if(typeof showTab==="function")showTab("papers");
  loadExistingPapers().then(function(){openExistingPaper(paperId);});
}
function resolveReport(i){
  reportsData.reports[i].status="resolved";reportsData.updated=today();
  publishFiles([{path:"docs/packs/reports.json",obj:reportsData,message:"Admin: resolve report"}],
    "repMsg","repProgress","Report resolved mark ho gayi.").then(renderReports);
}

/* ---------- Backup ---------- */
function downloadBackup(){
  msg("backupMsg","Backup tayyar ho raha hai…","info");
  Promise.all([
    ghGetJson("docs/packs/pins.json",{}),
    ghGetJson("docs/packs/custom-papers/index.json",{}),
    ghGetJson("docs/packs/corrections.json",{}),
    ghGetJson("docs/packs/calendar.json",{}),
    ghGetJson("docs/packs/syllabus-corrections.json",{}),
    ghGetJson("docs/packs/reports.json",{})
  ]).then(function(parts){
    var bundle={app:"Afzal Academy",backupDate:new Date().toISOString(),
      pins:parts[0],customPapersIndex:parts[1],corrections:parts[2],
      calendar:parts[3],syllabusCorrections:parts[4],reports:parts[5]};
    var blob=new Blob([JSON.stringify(bundle,null,1)],{type:"application/json"});
    var a=document.createElement("a");
    a.href=URL.createObjectURL(blob);
    a.download="afzal-academy-backup-"+today()+".json";
    a.click();URL.revokeObjectURL(a.href);
    msg("backupMsg","✅ Backup download ho gaya. Is file ko mehfooz jagah rakhein.","ok");
  }).catch(function(e){msg("backupMsg","Backup nahi bana ("+e.message+").","err");});
}
