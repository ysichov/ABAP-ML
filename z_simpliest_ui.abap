*&---------------------------------------------------------------------*
*& Include Z_SIMPLIEST_UI: SAP GUI window with an HTML page
*& Every link raises SAPEVENT, ABAP calculates and loads the page again
*&---------------------------------------------------------------------*
CLASS lcl_ui DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS run.
    CLASS-METHODS build_html RETURNING VALUE(rv_html) TYPE string.
  PRIVATE SECTION.
    CLASS-DATA mo_box     TYPE REF TO cl_gui_dialogbox_container.
    CLASS-DATA mo_html    TYPE REF TO cl_gui_html_viewer.
    CLASS-DATA mo_ml      TYPE REF TO lcl_ml.
    CLASS-DATA mt_samples TYPE lcl_data=>ty_samples.
    CLASS-DATA mv_px      TYPE string.     "picture on the screen, 9 characters 0/1
    CLASS-METHODS picture IMPORTING iv_px TYPE string iv_class TYPE string iv_links TYPE abap_bool RETURNING VALUE(rv_html) TYPE string.
    CLASS-METHODS weights RETURNING VALUE(rv_html) TYPE string.
    CLASS-METHODS answer IMPORTING iv_is_x TYPE abap_bool RETURNING VALUE(rv_text) TYPE string.
    CLASS-METHODS open RETURNING VALUE(rv_ok) TYPE abap_bool.
    CLASS-METHODS load_page.
    CLASS-METHODS free.
    CLASS-METHODS on_close FOR EVENT close OF cl_gui_dialogbox_container.
    CLASS-METHODS on_sapevent FOR EVENT sapevent OF cl_gui_html_viewer IMPORTING action.
ENDCLASS.

CLASS lcl_ui IMPLEMENTATION.
  METHOD run.
    IF open( ) = abap_false.
      RETURN.
    ENDIF.
    mo_ml = NEW lcl_ml( ).
    mt_samples = lcl_data=>get( ).
    mv_px = `101010101`.
    load_page( ).
  ENDMETHOD.

  METHOD on_sapevent.
    DATA lv_off TYPE i.
    CASE action.
      WHEN 'train'.
        mo_ml->train( mt_samples ).
      WHEN 'reset'.
        mo_ml->reset( ).
      WHEN OTHERS.                         "cell0 ... cell8: switch the pixel
        lv_off = action+4(1).
        IF mv_px+lv_off(1) = '1'.
          REPLACE SECTION OFFSET lv_off LENGTH 1 OF mv_px WITH `0`.
        ELSE.
          REPLACE SECTION OFFSET lv_off LENGTH 1 OF mv_px WITH `1`.
        ENDIF.
    ENDCASE.
    load_page( ).
  ENDMETHOD.

  METHOD build_html.
    rv_html =
      `<!doctype html><html lang="en"><head><meta charset="utf-8">` &&
      `<meta http-equiv="X-UA-Compatible" content="IE=edge"><title>Recognize X</title><style>` &&
      `body{font:14px Segoe UI,Arial,sans-serif;color:#1d3446;background:#fff;margin:14px}` &&
      `h2{font-size:14px;margin:0 0 6px}.box{display:inline-block;vertical-align:top;margin:12px 30px 8px 0}` &&
      `a.btn{display:inline-block;padding:6px 12px;margin-right:6px;border:1px solid #17598f;border-radius:4px;color:#17598f;text-decoration:none}` &&
      `table{border-collapse:collapse}.big td{width:56px;height:56px;border:1px solid #9db4c6;text-align:center;font-size:18px}` &&
      `.big a{display:block;width:56px;height:56px}.mini td{width:9px;height:9px;border:1px solid #dfe7ed;padding:0}` &&
      `td.on{background:#1d3446}.plus{background:#cfe0f0}.minus{background:#f6cfc6}` &&
      `.list td,.list th{padding:3px 10px;text-align:center;border-bottom:1px solid #dfe7ed}.list .mini td{padding:0;border:1px solid #dfe7ed}` &&
      `.answer{font-size:18px;font-weight:600;margin-top:8px}.ok{color:#17703f}.bad{color:#b3341f}` &&
      `</style></head><body><div><a class="btn" href="sapevent:train">Training pass</a>` &&
      `<a class="btn" href="sapevent:reset">Reset model</a></div>`.

    rv_html = rv_html &&
      `<div class="box"><h2>Picture: click a cell</h2>` &&
      picture( iv_px = mv_px iv_class = `big` iv_links = abap_true ) &&
      |<div class="answer">{ answer( mo_ml->is_x( mv_px ) ) }</div>| &&
      |<div>Score: { mo_ml->score( mv_px ) } (X when above 0)</div></div>| &&
      `<div class="box"><h2>Weights</h2>` && weights( ) &&
      |<div style="margin-top:8px">Bias: { mo_ml->mv_bias }</div></div>|.

    rv_html = rv_html && `<div class="box"><h2>Training samples</h2><table class="list">` &&
      `<tr><th>Picture</th><th>Correct</th><th>Score</th><th>Model</th></tr>`.
    LOOP AT mt_samples INTO DATA(ls_sample).
      DATA(lv_is_x) = mo_ml->is_x( ls_sample-px ).
      DATA(lv_class) = `bad`.
      IF lv_is_x = ls_sample-is_x.
        lv_class = `ok`.
      ENDIF.
      rv_html = rv_html && `<tr><td>` &&
        picture( iv_px = ls_sample-px iv_class = `mini` iv_links = abap_false ) &&
        |</td><td>{ answer( ls_sample-is_x ) }</td><td>{ mo_ml->score( ls_sample-px ) }</td>| &&
        |<td class="{ lv_class }">{ answer( lv_is_x ) }</td></tr>|.
    ENDLOOP.

    rv_html = rv_html && `</table></div><div class="box"><h2>History</h2><table class="list">` &&
      `<tr><th>Pass</th><th>Errors</th></tr>`.
    LOOP AT mo_ml->mt_errors INTO DATA(lv_errors).
      rv_html = rv_html && |<tr><td>{ sy-tabix }</td><td>{ lv_errors }</td></tr>|.
    ENDLOOP.
    rv_html = rv_html && `</table></div></body></html>`.
  ENDMETHOD.

  METHOD picture.
    DATA lv_off TYPE i.
    rv_html = |<table class="{ iv_class }">|.
    DO 9 TIMES.
      lv_off = sy-index - 1.
      IF lv_off MOD 3 = 0.
        rv_html = rv_html && `<tr>`.
      ENDIF.
      IF iv_px+lv_off(1) = '1'.
        rv_html = rv_html && `<td class="on">`.
      ELSE.
        rv_html = rv_html && `<td>`.
      ENDIF.
      IF iv_links = abap_true.
        rv_html = rv_html && |<a href="sapevent:cell{ lv_off }"></a>|.
      ENDIF.
      rv_html = rv_html && `</td>`.
      IF lv_off MOD 3 = 2.
        rv_html = rv_html && `</tr>`.
      ENDIF.
    ENDDO.
    rv_html = rv_html && `</table>`.
  ENDMETHOD.

  METHOD weights.
    DATA lv_class TYPE string.
    rv_html = `<table class="big">`.
    LOOP AT mo_ml->mt_weights INTO DATA(lv_weight).
      DATA(lv_pos) = sy-tabix.
      IF lv_pos MOD 3 = 1.
        rv_html = rv_html && `<tr>`.
      ENDIF.
      CLEAR lv_class.
      IF lv_weight > 0.
        lv_class = `plus`.
      ELSEIF lv_weight < 0.
        lv_class = `minus`.
      ENDIF.
      rv_html = rv_html && |<td class="{ lv_class }">{ lv_weight }</td>|.
      IF lv_pos MOD 3 = 0.
        rv_html = rv_html && `</tr>`.
      ENDIF.
    ENDLOOP.
    rv_html = rv_html && `</table>`.
  ENDMETHOD.

  METHOD answer.
    rv_text = `not X`.
    IF iv_is_x = abap_true.
      rv_text = `X`.
    ENDIF.
  ENDMETHOD.

  METHOD open.
    DATA lt_events TYPE cntl_simple_events.
    DATA ls_event  TYPE cntl_simple_event.
    free( ).
    CREATE OBJECT mo_box
      EXPORTING  width    = 1060
                 height   = 640
                 top      = 20
                 left     = 20
                 caption  = 'Recognize X'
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
ENDCLASS.
