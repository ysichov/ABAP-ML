*&---------------------------------------------------------------------*
*& Include Z_DIGITS_UI: SAP GUI window, HTML, CSS and JS of the page
*& JS only draws and plays the exam; buttons that need the model raise SAPEVENT,
*& ABAP calculates and loads the page again
*&---------------------------------------------------------------------*
CLASS lcl_exam DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS run.
    CLASS-METHODS build_html RETURNING VALUE(rv_html) TYPE string.
  PRIVATE SECTION.
    CLASS-DATA mo_box  TYPE REF TO cl_gui_dialogbox_container.
    CLASS-DATA mo_html TYPE REF TO cl_gui_html_viewer.
    CLASS-DATA mt_page TYPE lcl_data=>ty_lines.
    CLASS-DATA mo_ml   TYPE REF TO lcl_ml.
    CLASS-DATA mv_pos   TYPE i.            "exam samples already played on the page
    CLASS-DATA mv_speed TYPE i.
    CLASS-DATA mt_draw  TYPE lcl_ml=>ty_vec. "mouse drawing, 64 cells
    CLASS-DATA mv_eval  TYPE abap_bool.    "show the answer for the drawing
    CLASS-METHODS add IMPORTING iv_line TYPE string.
    CLASS-METHODS add_data.
    CLASS-METHODS join IMPORTING it_vec TYPE lcl_ml=>ty_vec iv_sep TYPE string RETURNING VALUE(rv_text) TYPE string.
    CLASS-METHODS open RETURNING VALUE(rv_ok) TYPE abap_bool.
    CLASS-METHODS load_page.
    CLASS-METHODS param IMPORTING it_query TYPE cnht_query_table iv_name TYPE string RETURNING VALUE(rv_value) TYPE string.
    CLASS-METHODS free.
    CLASS-METHODS on_close FOR EVENT close OF cl_gui_dialogbox_container.
    CLASS-METHODS on_sapevent FOR EVENT sapevent OF cl_gui_html_viewer IMPORTING action query_table.
ENDCLASS.

CLASS lcl_exam IMPLEMENTATION.
  METHOD run.
    IF open( ) = abap_false.
      RETURN.
    ENDIF.
    mo_ml = NEW lcl_ml( lcl_data=>get( ) ).
    mv_pos = 0.
    mv_speed = 150.
    mv_eval = abap_false.
    CLEAR mt_draw.
    DO 64 TIMES.
      APPEND 0 TO mt_draw.
    ENDDO.
    load_page( ).
  ENDMETHOD.

  METHOD on_sapevent.
    DATA lv_px    TYPE string.
    DATA lv_off   TYPE i.
    DATA lv_value TYPE i.
    mv_pos = param( it_query = query_table iv_name = `pos` ).
    mv_speed = param( it_query = query_table iv_name = `speed` ).
    lv_px = param( it_query = query_table iv_name = `px` ).
    CLEAR mt_draw.
    DO 64 TIMES.
      lv_off = sy-index - 1.
      lv_value = lv_px+lv_off(1).
      APPEND lv_value TO mt_draw.
    ENDDO.
    IF param( it_query = query_table iv_name = `done` ) = `1`.
      mo_ml->exam_taken( ).
    ENDIF.
    mv_eval = abap_false.

    CASE action.
      WHEN 'train'.
        mo_ml->train( ).
        mv_pos = 0.
      WHEN 'reset'.
        mo_ml->reset( ).
        mv_pos = 0.
      WHEN 'aug_on'.
        mo_ml->set_aug( abap_true ).
        mv_pos = 0.
      WHEN 'aug_off'.
        mo_ml->set_aug( abap_false ).
        mv_pos = 0.
      WHEN 'eval'.
        mv_eval = abap_true.
      WHEN OTHERS.
        ASSERT 1 = 0.                      "unknown action from the page
    ENDCASE.
    load_page( ).
  ENDMETHOD.

  METHOD param.
    READ TABLE it_query WITH KEY name = iv_name INTO DATA(ls_query).
    ASSERT sy-subrc = 0.                   "the page always sends all parameters
    rv_value = ls_query-value.
  ENDMETHOD.

  METHOD open.
    DATA lt_events TYPE cntl_simple_events.
    DATA ls_event  TYPE cntl_simple_event.
    free( ).
    CREATE OBJECT mo_box
      EXPORTING  width    = 1120
                 height   = 720
                 top      = 20
                 left     = 20
                 caption  = 'Exam: 8x8 digits'
                 lifetime = 2
      EXCEPTIONS OTHERS   = 1.
    IF sy-subrc <> 0.
      CLEAR mo_box.
      MESSAGE 'Window could not be created' TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    SET HANDLER on_close FOR mo_box.
    CREATE OBJECT mo_html
      EXPORTING  parent = mo_box
      EXCEPTIONS OTHERS = 1.
    IF sy-subrc <> 0.
      CLEAR mo_html.
      free( ).
      MESSAGE 'HTML viewer is not available' TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    ls_event-eventid = cl_gui_html_viewer=>m_id_sapevent.
    ls_event-appl_event = abap_false.      "system event: the handler runs without PAI
    APPEND ls_event TO lt_events.
    mo_html->set_registered_events(
      EXPORTING  events = lt_events
      EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc <> 0.
      free( ).
      MESSAGE 'Page events could not be registered' TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    SET HANDLER on_sapevent FOR mo_html.
    rv_ok = abap_true.
  ENDMETHOD.

  METHOD load_page.
    DATA lt_bin TYPE solix_tab.
    DATA lv_url TYPE w3url.
    DATA(lv_bytes) = cl_abap_codepage=>convert_to( source = build_html( ) ). "UTF-8
    CALL FUNCTION 'SCMS_XSTRING_TO_BINARY'
      EXPORTING buffer     = lv_bytes
      TABLES    binary_tab = lt_bin.
    mo_html->load_data(
      EXPORTING  size         = xstrlen( lv_bytes )
      IMPORTING  assigned_url = lv_url
      CHANGING   data_table   = lt_bin
      EXCEPTIONS OTHERS       = 1 ).
    IF sy-subrc <> 0.
      free( ).
      MESSAGE 'Page could not be loaded' TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    mo_html->show_url( url = lv_url ).
    cl_gui_cfw=>flush( ).
  ENDMETHOD.

  METHOD free.
    IF mo_html IS BOUND.
      mo_html->free( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    IF mo_box IS BOUND.
      mo_box->free( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    CLEAR: mo_html, mo_box.
  ENDMETHOD.

  METHOD on_close.
    free( ).
  ENDMETHOD.

  METHOD add.
    APPEND iv_line TO mt_page.
  ENDMETHOD.

  METHOD build_html.
    CLEAR mt_page.
    add( `<!doctype html><html lang="en"><head><meta charset="utf-8">` ).
    add( `<meta http-equiv="X-UA-Compatible" content="IE=edge"><title>Exam: 8x8 digits</title>` ).
    add( `<style>` ).
    add( `body{font:14px Segoe UI,Arial,sans-serif;color:#1d3446;background:#fff;margin:14px}` ).
    add( `button,select{font:inherit;color:inherit;background:#fff;border:1px solid #9db4c6;border-radius:4px}` ).
    add( `button,select{padding:5px 11px;margin:0 6px 6px 0;cursor:pointer}` ).
    add( `button:hover{background:#eaf3fb}button.main{background:#17598f;border-color:#17598f;color:#fff}` ).
    add( `button:focus,select:focus{outline:2px solid #e0a100}` ).
    add( `.box{display:inline-block;vertical-align:top;margin:8px 18px 8px 0}` ).
    add( `h2{font-size:14px;margin:0 0 6px;font-weight:600}` ).
    add( `.note{color:#526b7d;font-size:12px;margin:4px 0;max-width:200px}` ).
    add( `#state{font-size:16px;margin:6px 0}` ).
    add( `#verdict{font-size:16px;font-weight:600;min-height:22px;margin-top:6px}` ).
    add( `.ok{color:#17703f}.bad{color:#b3341f}` ).
    add( `table{border-collapse:collapse}td,th{font-size:12px;text-align:center;padding:0;font-weight:normal}` ).
    add( `#conf td{width:27px;height:23px;border:1px solid #dfe7ed}#conf th{width:27px;height:23px;color:#526b7d}` ).
    add( `#hist td,#hist th{padding:3px 10px;border-bottom:1px solid #dfe7ed}` ).
    add( `.bar td{height:23px;font-size:13px}.track{width:210px;position:relative;height:15px;background:#f1f5f8}` ).
    add( `.fill{position:absolute;top:0;height:15px}` ).
    add( `.bar tr{cursor:pointer}.bar tr.sel td{background:#fff3cf}` ).
    add( `.w{display:inline-block;text-align:center;margin:0 10px 6px 0;cursor:pointer;padding:3px;border:2px solid #fff}` ).
    add( `.w.sel{border-color:#e0a100}` ).
    add( `.miss{display:inline-block;text-align:center;margin:0 7px 6px 0;font-size:12px;cursor:pointer}` ).
    add( `canvas{display:block}` ).
    add( `</style></head><body>` ).
    add( `<div>` ).
    add( `<button id="bTrain">Training pass</button>` ).
    add( `<button id="bPlay" class="main">Start exam</button>` ).
    add( `<button id="bNext">Next digit</button>` ).
    add( `<button id="bAll">Run to the end</button>` ).
    add( `<button id="bReset">Reset model</button>` ).
    add( `<label>Speed <select id="speed"><option value="700">slow</option>` ).
    add( `<option value="150">medium</option><option value="20">fast</option></select></label>` ).
    add( `</div>` ).
    add( `<label><input type="checkbox" id="aug"> Also train on mouse-style drawings (changing this resets the model)</label>` ).
    add( `<div id="state"></div>` ).
    add( `<div>` ).
    add( `<div class="box"><h2>Image</h2><canvas id="img" width="200" height="200"></canvas>` ).
    add( `<div id="verdict"></div></div>` ).
    add( `<div class="box"><h2>Draw (8x8)</h2><canvas id="draw" width="200" height="200" style="cursor:crosshair;border:1px solid #9db4c6"></canvas>` ).
    add( `<div style="margin-top:6px"><button id="bEval" class="main">Evaluate</button><button id="bClear">Clear</button></div></div>` ).
    add( `<div class="box"><h2>Scores: the highest wins</h2><table class="bar" id="bars"></table></div>` ).
    add( `<div class="box"><h2 id="cTitle"></h2><canvas id="contrib" width="200" height="200"></canvas>` ).
    add( `<div class="note">Pixel * weight. Blue: a vote for this digit, red: against. Click a score to select a digit.</div></div>` ).
    add( `</div>` ).
    add( `<div><h2>Model weights: what it considers similar to each digit</h2><div id="weights"></div></div>` ).
    add( `<div>` ).
    add( `<div class="box"><h2>Answers: row - correct digit, column - answer</h2><table id="conf"></table></div>` ).
    add( `<div class="box"><h2>History</h2><table id="hist"></table></div>` ).
    add( `<div class="box" style="max-width:420px"><h2>Exam mistakes</h2><div id="misses"></div></div>` ).
    add( `</div>` ).
    add( `<script>` ).
    add_data( ).
    add( `</script>` ).
    add( `<script>` ).
    add( `(function(){` ).
    add( `/* From ABAP: I images, L labels, S scores, A answers of the exam; W weights; H history; Q page state */` ).
    add( `var N=65,TOTAL=I.length,imgs=I.map(digits),pos,ok,conf,cur,sel,timer=null,useDraw=false,drawBuf=digits(Q.draw),drawing=0;` ).
    add( `function digits(s){return s.split('').map(Number);}` ).
    add( `function clearDraw(){for(var i=0;i<64;i++)drawBuf[i]=0;grid(el('draw'),drawBuf,8,true);}` ).
    add( `function send(a){stop();var l=document.createElement('a');l.href='sapevent:'+a+'?pos='+pos+'&done='+` ).
    add( `(H[H.length-1].x===null?0:1)+'&speed='+el('speed').value+'&px='+drawBuf.join('');document.body.appendChild(l);l.click();}` ).
    add( `function resetExam(){stop();pos=0;ok=0;conf=[];for(var i=0;i<100;i++)conf.push(0);` ).
    add( `cur=0;sel=null;useDraw=false;el('misses').innerHTML='';}` ).
    add( `function step(draw){if(pos>=TOTAL)return false;cur=pos;sel=null;useDraw=false;` ).
    add( `var a=A[cur],t=L[cur];pos++;conf[t*10+a]++;if(a===t)ok++;else addMiss(cur,a);` ).
    add( `if(pos===TOTAL)H[H.length-1].x=ok;` ).
    add( `if(draw){drawCase();drawState();drawConf();if(pos===TOTAL)drawHist();}return pos<TOTAL;}` ).
    add( `function el(id){return document.getElementById(id);}` ).
    add( `function stop(){if(timer)clearTimeout(timer);timer=null;label();}` ).
    add( `function label(){el('bPlay').innerHTML=timer?'Pause':(pos>=TOTAL?'Restart exam':` ).
    add( `(pos?'Continue':'Start exam'));}` ).
    add( `function tick(){timer=null;if(step(true))timer=setTimeout(tick,+el('speed').value);label();}` ).
    add( `function color(v,m){var t=m?Math.min(1,Math.abs(v)/m):0,c=v>=0?[23,89,143]:[190,62,38];` ).
    add( `return 'rgb('+c.map(function(x){return Math.round(247+(x-247)*t);}).join(',')+')';}` ).
    add( `function grid(cv,vals,m,gray){var c=cv.getContext('2d'),z=cv.width/8;` ).
    add( `c.clearRect(0,0,cv.width,cv.height);` ).
    add( `for(var i=0;i<64;i++){var g=Math.round(245-vals[i]*27);` ).
    add( `c.fillStyle=gray?'rgb('+g+','+g+','+g+')':color(vals[i],m);` ).
    add( `c.fillRect((i%8)*z,Math.floor(i/8)*z,z-(z>9?1:0),z-(z>9?1:0));}}` ).
    add( `function maxAbs(a){return a.reduce(function(m,v){return Math.max(m,Math.abs(v));},0);}` ).
    add( `function drawCase(){var p=useDraw?Q.p:imgs[cur],s=useDraw?Q.s:S[cur],a=useDraw?Q.a:A[cur],t=useDraw?null:L[cur],m=maxAbs(s);` ).
    add( `var d0=sel===null?a:sel,h='',v=el('verdict'),shown=useDraw||pos>0||sel!==null;` ).
    add( `grid(el('img'),p,8,true);` ).
    add( `for(var d=0;d<10;d++){var w=m?Math.abs(s[d])/m*105:0;` ).
    add( `h+='<tr data-d="'+d+'"'+(d===d0?' class="sel"':'')+'><td style="width:22px">'+` ).
    add( `(d===a?'<b>'+d+'</b>':d)+'</td><td><div class="track"><div class="fill" style="background:'+` ).
    add( `(s[d]>=0?'#17598f':'#be3e26')+';width:'+w+'px;left:'+(s[d]>=0?105:105-w)+` ).
    add( `'px"></div></div></td><td style="width:62px;text-align:right">'+s[d]+'</td></tr>';}` ).
    add( `el('bars').innerHTML=h;` ).
    add( `if(shown){if(useDraw){v.className='';v.innerHTML='Model answer: '+a;}` ).
    add( `else{v.className=a===t?'ok':'bad';v.innerHTML=a===t?'Answer '+a+', correct':'Answer '+a+', but it is '+t;}}` ).
    add( `else{v.className='';v.innerHTML='Exam not started';}` ).
    add( `el('cTitle').innerHTML='Why score "'+d0+'" = '+s[d0];` ).
    add( `var c=[];for(var i=0;i<64;i++)c.push(p[i]*W[d0*N+i]);grid(el('contrib'),c,maxAbs(c));` ).
    add( `var ws=el('weights').children;for(var q=0;q<ws.length;q++)ws[q].className=q===d0?'w sel':'w';}` ).
    add( `function drawWeights(){var m=maxAbs(W),b=el('weights');b.innerHTML='';` ).
    add( `for(var d=0;d<10;d++){var x=document.createElement('div'),c=document.createElement('canvas');` ).
    add( `x.className='w';x.setAttribute('data-d',d);c.width=c.height=72;` ).
    add( `grid(c,W.slice(d*N,d*N+64),m);x.appendChild(c);` ).
    add( `x.appendChild(document.createTextNode(String(d)));b.appendChild(x);}}` ).
    add( `function drawState(){el('state').innerHTML='Training passes: <b>'+H[H.length-1].p+'</b>. Exam: '+pos+' of '+TOTAL+` ).
    add( `', correct <b>'+ok+'</b>'+(pos?' ('+(ok/pos*100).toFixed(1)+'%)':'');}` ).
    add( `function drawConf(){var h='<tr><th></th>';for(var d=0;d<10;d++)h+='<th>'+d+'</th>';h+='</tr>';` ).
    add( `for(var t=0;t<10;t++){h+='<tr><th>'+t+'</th>';for(var a=0;a<10;a++){var n=conf[t*10+a];` ).
    add( `h+='<td style="background:'+(n?(a===t?'#cfe8d9':'#f6cfc6'):'#fff')+'">'+(n||'')+'</td>';}h+='</tr>';}` ).
    add( `el('conf').innerHTML=h;}` ).
    add( `function drawHist(){var h='<tr><th>Pass</th><th>Training errors</th><th>Exam</th></tr>';` ).
    add( `H.forEach(function(r){h+='<tr><td>'+(r.p||'empty')+'</td><td>'+(r.e===null?'-':r.e)+` ).
    add( `'</td><td>'+(r.x===null?'not taken':r.x+' of '+TOTAL)+'</td></tr>';});el('hist').innerHTML=h;}` ).
    add( `function addMiss(k,a){var x=document.createElement('div'),c=document.createElement('canvas');` ).
    add( `x.className='miss';x.setAttribute('data-k',k);c.width=c.height=32;grid(c,imgs[k],8,true);` ).
    add( `x.appendChild(c);x.appendChild(document.createTextNode(L[k]+' → '+a));el('misses').appendChild(x);}` ).
    add( `function drawAll(){drawWeights();drawCase();drawState();drawConf();drawHist();label();}` ).
    add( `function attr(e,box,name){var n=e.target;while(n&&n!==box){` ).
    add( `if(n.getAttribute&&n.getAttribute(name)!==null)return +n.getAttribute(name);n=n.parentNode;}return null;}` ).
    add( `function pick(id){el(id).onclick=function(e){var d=attr(e,this,'data-d');if(d!==null){stop();sel=d;drawCase();}};}` ).
    add( `pick('bars');pick('weights');` ).
    add( `el('misses').onclick=function(e){var k=attr(e,this,'data-k');if(k!==null){stop();cur=k;sel=null;useDraw=false;drawCase();}};` ).
    add( `function paint(e){var r=el('draw').getBoundingClientRect(),x=Math.floor((e.clientX-r.left)/(r.width/8)),y=Math.floor((e.clientY-r.top)/(r.height/8));` ).
    add( `if(x>=0&&x<8&&y>=0&&y<8){drawBuf[y*8+x]=drawing>0?9:0;grid(el('draw'),drawBuf,8,true);stop();}}` ).
    add( `el('draw').oncontextmenu=function(){return false;};` ).
    add( `el('draw').onmousedown=function(e){drawing=(e.button===2||e.shiftKey)?-1:1;paint(e);};` ).
    add( `el('draw').onmousemove=function(e){if(drawing)paint(e);};` ).
    add( `document.onmouseup=function(){drawing=0;};` ).
    add( `el('bClear').onclick=function(){clearDraw();if(useDraw){useDraw=false;sel=null;drawCase();}};` ).
    add( `el('bEval').onclick=function(){send('eval');};` ).
    add( `el('bTrain').onclick=function(){send('train');};el('bReset').onclick=function(){send('reset');};` ).
    add( `el('bNext').onclick=function(){stop();step(true);label();};` ).
    add( `el('bAll').onclick=function(){stop();while(step(false)){}drawAll();};` ).
    add( `el('bPlay').onclick=function(){if(timer){stop();return;}if(pos>=TOTAL){resetExam();drawAll();}tick();};` ).
    add( `el('aug').onclick=function(){send(this.checked?'aug_on':'aug_off');};` ).
    add( `el('speed').value=Q.speed;el('aug').checked=Q.aug;grid(el('draw'),drawBuf,8,true);` ).
    add( `resetExam();while(pos<Q.pos)step(false);useDraw=Q.on;drawAll();` ).
    add( `})();` ).
    add( `</script></body></html>` ).
    CONCATENATE LINES OF mt_page INTO rv_html SEPARATED BY cl_abap_char_utilities=>newline.
  ENDMETHOD.

  METHOD add_data.
    "everything the page shows, calculated by the model
    DATA: lv_px TYPE string, lv_labels TYPE string, lv_scores TYPE string,
          lv_answers TYPE string, lv_sep TYPE string, lv_exam TYPE string, lv_errors TYPE string.
    DATA lt_px TYPE lcl_ml=>ty_vec.

    add( `var I=[` ).
    LOOP AT mo_ml->mt_exam ASSIGNING FIELD-SYMBOL(<ls_exam>).
      lv_px = join( it_vec = <ls_exam>-px iv_sep = `` ).
      add( |{ lv_sep }"{ lv_px }"| ).
      lv_labels = |{ lv_labels }{ lv_sep }{ <ls_exam>-label }|.
      lv_answers = |{ lv_answers }{ lv_sep }{ <ls_exam>-answer }|.
      lv_scores = |{ lv_scores }{ lv_sep }[{ join( it_vec = <ls_exam>-scores iv_sep = `,` ) }]|.
      lv_sep = `,`.
    ENDLOOP.
    add( `];` ).
    add( |var L=[{ lv_labels }],A=[{ lv_answers }];| ).
    add( |var S=[{ lv_scores }];| ).
    add( |var W=[{ join( it_vec = mo_ml->mt_weights iv_sep = `,` ) }];| ).

    add( `var H=[` ).
    CLEAR lv_sep.
    LOOP AT mo_ml->mt_hist ASSIGNING FIELD-SYMBOL(<ls_hist>).
      lv_errors = `null`.
      IF <ls_hist>-errors <> lcl_ml=>c_none.
        lv_errors = |{ <ls_hist>-errors }|.
      ENDIF.
      lv_exam = `null`.
      IF <ls_hist>-exam <> lcl_ml=>c_none.
        lv_exam = |{ <ls_hist>-exam }|.
      ENDIF.
      add( lv_sep && `{p:` && |{ <ls_hist>-pass }| && `,e:` && lv_errors && `,x:` && lv_exam && `}` ).
      lv_sep = `,`.
    ENDLOOP.
    add( `];` ).

    add( |var Q=\{pos:{ mv_pos },speed:{ mv_speed },draw:"{ join( it_vec = mt_draw iv_sep = `` ) }"| ).
    IF mo_ml->mv_aug = abap_true.
      add( `,aug:true` ).
    ELSE.
      add( `,aug:false` ).
    ENDIF.
    IF mv_eval = abap_true.
      lt_px = mo_ml->norm_draw( mt_draw ).
      DATA(lt_scores) = mo_ml->scores( it_px = lt_px it_w = mo_ml->mt_weights ).
      add( |,on:true,p:[{ join( it_vec = lt_px iv_sep = `,` ) }]| ).
      add( |,s:[{ join( it_vec = lt_scores iv_sep = `,` ) }],a:{ mo_ml->best( lt_scores ) }| ).
    ELSE.
      add( `,on:false` ).
    ENDIF.
    add( `};` ).
  ENDMETHOD.

  METHOD join.
    DATA lt_text TYPE lcl_data=>ty_lines.
    LOOP AT it_vec ASSIGNING FIELD-SYMBOL(<lv_value>).
      APPEND |{ <lv_value> }| TO lt_text.
    ENDLOOP.
    CONCATENATE LINES OF lt_text INTO rv_text SEPARATED BY iv_sep.
  ENDMETHOD.
ENDCLASS.
