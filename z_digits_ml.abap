*&---------------------------------------------------------------------*
*& Include Z_DIGITS_ML: the model in ABAP: data preparation, training, scores
*& Averaged multiclass perceptron: 10 digits x (64 pixels + bias)
*&---------------------------------------------------------------------*
CLASS lcl_ml DEFINITION.
  PUBLIC SECTION.
    CONSTANTS c_train TYPE i VALUE 1437.   "first rows are for training, the rest is the exam
    CONSTANTS c_n     TYPE i VALUE 65.     "64 pixels + bias
    CONSTANTS c_none  TYPE i VALUE -1.     "no value in the history
    TYPES ty_vec TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    TYPES ty_float TYPE STANDARD TABLE OF f WITH DEFAULT KEY.
    TYPES: BEGIN OF ty_sample,
             px     TYPE ty_vec,           "65 values
             label  TYPE i,                "correct digit
             scores TYPE ty_vec,           "10 scores, filled for exam samples only
             answer TYPE i,                "filled for exam samples only
           END OF ty_sample.
    TYPES ty_samples TYPE STANDARD TABLE OF ty_sample WITH DEFAULT KEY.
    TYPES: BEGIN OF ty_hist,
             pass   TYPE i,
             errors TYPE i,
             exam   TYPE i,
           END OF ty_hist.
    TYPES ty_hists TYPE STANDARD TABLE OF ty_hist WITH DEFAULT KEY.

    DATA mt_exam    TYPE ty_samples READ-ONLY.
    DATA mt_weights TYPE ty_vec READ-ONLY.  "averaged weights: digit * 65 + pixel
    DATA mt_hist    TYPE ty_hists READ-ONLY.
    DATA mv_pass    TYPE i READ-ONLY.
    DATA mv_aug     TYPE abap_bool READ-ONLY.

    METHODS constructor IMPORTING it_lines TYPE lcl_data=>ty_lines.
    METHODS set_aug IMPORTING iv_aug TYPE abap_bool.
    METHODS reset.
    METHODS train.
    METHODS exam_taken.
    METHODS scores IMPORTING it_px TYPE ty_vec it_w TYPE ty_vec RETURNING VALUE(rt_scores) TYPE ty_vec.
    METHODS best IMPORTING it_scores TYPE ty_vec RETURNING VALUE(rv_digit) TYPE i.
    METHODS norm_draw IMPORTING it_px TYPE ty_vec RETURNING VALUE(rt_px) TYPE ty_vec.
  PRIVATE SECTION.
    DATA mt_base TYPE ty_samples.          "training samples as they are in the data
    DATA mt_set  TYPE ty_samples.          "training samples + mouse-style drawings
    DATA mt_w0   TYPE ty_vec.              "current weights
    DATA mt_u    TYPE ty_float.            "sum of step number * weight change, for averaging
    DATA mv_cnt  TYPE i.                   "samples seen so far
    METHODS build_set.
    METHODS take_exam.
    METHODS shift IMPORTING it_px TYPE ty_vec iv_digit TYPE i iv_sign TYPE i.
    METHODS thin IMPORTING it_px TYPE ty_vec RETURNING VALUE(rt_px) TYPE ty_vec.
    METHODS small IMPORTING it_px TYPE ty_vec RETURNING VALUE(rt_px) TYPE ty_vec.
    METHODS zeros IMPORTING iv_count TYPE i RETURNING VALUE(rt_vec) TYPE ty_vec.
ENDCLASS.

CLASS lcl_ml IMPLEMENTATION.
  METHOD constructor.
    DATA ls_sample TYPE ty_sample.
    DATA lv_off    TYPE i.
    DATA lv_value  TYPE i.
    LOOP AT it_lines INTO DATA(lv_line).
      DATA(lv_row) = sy-tabix.
      CLEAR ls_sample.
      DO 64 TIMES.
        lv_off = sy-index - 1.
        lv_value = lv_line+lv_off(1).
        APPEND lv_value TO ls_sample-px.
      ENDDO.
      APPEND 1 TO ls_sample-px.
      ls_sample-label = lv_line+64(1).
      IF lv_row <= c_train.
        APPEND ls_sample TO mt_base.
      ELSE.
        APPEND ls_sample TO mt_exam.
      ENDIF.
    ENDLOOP.
    mv_aug = abap_true.
    reset( ).
  ENDMETHOD.

  METHOD set_aug.
    mv_aug = iv_aug.
    CLEAR mt_set.
    reset( ).
  ENDMETHOD.

  METHOD reset.
    DATA ls_hist TYPE ty_hist.
    DATA lv_zero TYPE f.
    mt_weights = zeros( 10 * c_n ).
    mt_w0 = mt_weights.
    CLEAR: mt_u, mt_hist, mv_cnt, mv_pass.
    DO 10 * c_n TIMES.
      APPEND lv_zero TO mt_u.
    ENDDO.
    ls_hist-errors = c_none.
    ls_hist-exam   = c_none.
    APPEND ls_hist TO mt_hist.
    take_exam( ).
  ENDMETHOD.

  METHOD train.
    DATA ls_hist TYPE ty_hist.
    DATA lv_avg  TYPE f.
    IF mt_set IS INITIAL.
      build_set( ).
    ENDIF.
    LOOP AT mt_set ASSIGNING FIELD-SYMBOL(<ls_sample>).
      mv_cnt = mv_cnt + 1.
      DATA(lv_answer) = best( scores( it_px = <ls_sample>-px it_w = mt_w0 ) ).
      IF lv_answer <> <ls_sample>-label.
        ls_hist-errors = ls_hist-errors + 1.
        shift( it_px = <ls_sample>-px iv_digit = <ls_sample>-label iv_sign = 1 ).
        shift( it_px = <ls_sample>-px iv_digit = lv_answer iv_sign = -1 ).
      ENDIF.
    ENDLOOP.
    "average of the weights over all samples seen, times 10
    LOOP AT mt_w0 ASSIGNING FIELD-SYMBOL(<lv_w0>).
      DATA(lv_idx) = sy-tabix.
      READ TABLE mt_u INDEX lv_idx ASSIGNING FIELD-SYMBOL(<lv_u>).
      READ TABLE mt_weights INDEX lv_idx ASSIGNING FIELD-SYMBOL(<lv_w>).
      lv_avg = <lv_w0>.
      lv_avg = lv_avg * ( mv_cnt + 1 ) - <lv_u>.
      lv_avg = lv_avg / mv_cnt * 10 + '0.5'.
      <lv_w> = floor( lv_avg ).
    ENDLOOP.
    mv_pass = mv_pass + 1.
    ls_hist-pass = mv_pass.
    ls_hist-exam = c_none.
    APPEND ls_hist TO mt_hist.
    take_exam( ).
  ENDMETHOD.

  METHOD shift.
    DATA lv_idx   TYPE i.
    DATA lv_delta TYPE i.
    DATA lv_step  TYPE f.
    lv_step = mv_cnt.
    LOOP AT it_px ASSIGNING FIELD-SYMBOL(<lv_px>).
      lv_idx = iv_digit * c_n + sy-tabix.
      lv_delta = iv_sign * <lv_px>.
      READ TABLE mt_w0 INDEX lv_idx ASSIGNING FIELD-SYMBOL(<lv_w0>).
      <lv_w0> = <lv_w0> + lv_delta.
      READ TABLE mt_u INDEX lv_idx ASSIGNING FIELD-SYMBOL(<lv_u>).
      <lv_u> = <lv_u> + lv_step * lv_delta.
    ENDLOOP.
  ENDMETHOD.

  METHOD scores.
    DATA lv_base TYPE i.
    DATA lv_idx  TYPE i.
    DATA lv_sum  TYPE i.
    DO 10 TIMES.
      lv_base = ( sy-index - 1 ) * c_n.
      lv_sum = 0.
      LOOP AT it_px ASSIGNING FIELD-SYMBOL(<lv_px>) WHERE table_line <> 0.
        lv_idx = lv_base + sy-tabix.
        READ TABLE it_w INDEX lv_idx ASSIGNING FIELD-SYMBOL(<lv_w>).
        lv_sum = lv_sum + <lv_px> * <lv_w>.
      ENDLOOP.
      APPEND lv_sum TO rt_scores.
    ENDDO.
  ENDMETHOD.

  METHOD best.
    DATA lv_max TYPE i.
    LOOP AT it_scores ASSIGNING FIELD-SYMBOL(<lv_score>).
      IF sy-tabix = 1 OR <lv_score> > lv_max.
        lv_max = <lv_score>.
        rv_digit = sy-tabix - 1.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD take_exam.
    LOOP AT mt_exam ASSIGNING FIELD-SYMBOL(<ls_exam>).
      <ls_exam>-scores = scores( it_px = <ls_exam>-px it_w = mt_weights ).
      <ls_exam>-answer = best( <ls_exam>-scores ).
    ENDLOOP.
  ENDMETHOD.

  METHOD exam_taken.
    "the exam was played to the end on the page: put the result into the history
    READ TABLE mt_hist INDEX lines( mt_hist ) ASSIGNING FIELD-SYMBOL(<ls_hist>).
    <ls_hist>-exam = 0.
    LOOP AT mt_exam ASSIGNING FIELD-SYMBOL(<ls_exam>).
      IF <ls_exam>-answer = <ls_exam>-label.
        <ls_hist>-exam = <ls_hist>-exam + 1.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD build_set.
    DATA ls_new TYPE ty_sample.
    DATA lt_bold TYPE ty_vec.
    LOOP AT mt_base ASSIGNING FIELD-SYMBOL(<ls_base>).
      APPEND <ls_base> TO mt_set.
      IF mv_aug = abap_false.
        CONTINUE.
      ENDIF.
      CLEAR lt_bold.
      LOOP AT <ls_base>-px ASSIGNING FIELD-SYMBOL(<lv_px>) TO 64.
        IF <lv_px> >= 4.
          APPEND 9 TO lt_bold.
        ELSE.
          APPEND 0 TO lt_bold.
        ENDIF.
      ENDLOOP.
      DATA(lt_thin) = thin( <ls_base>-px ).
      ls_new-label = <ls_base>-label.
      ls_new-px = norm_draw( lt_bold ).
      APPEND ls_new TO mt_set.
      ls_new-px = norm_draw( lt_thin ).
      APPEND ls_new TO mt_set.
      ls_new-px = norm_draw( small( lt_thin ) ).
      APPEND ls_new TO mt_set.
    ENDLOOP.
  ENDMETHOD.

  METHOD norm_draw.
    "Normalize the drawing to look like the training digits:
    "8 rows high, up to 5 wide, same position
    DATA: lv_x0 TYPE i VALUE 8, lv_x1 TYPE i VALUE -1,
          lv_y0 TYPE i VALUE 8, lv_y1 TYPE i VALUE -1,
          lv_x  TYPE i, lv_y TYPE i, lv_idx TYPE i,
          lv_sw TYPE i, lv_sh TYPE i, lv_tw TYPE i, lv_th TYPE i,
          lv_ox TYPE i, lv_oy TYPE i,
          lv_ix TYPE i, lv_iy TYPE i, lv_ix2 TYPE i, lv_iy2 TYPE i,
          lv_gx TYPE f, lv_gy TYPE f, lv_fx TYPE f, lv_fy TYPE f,
          lv_near TYPE f, lv_value TYPE f,
          lt_t TYPE ty_float.
    CONSTANTS lc_blur TYPE f VALUE '0.1'.
    CONSTANTS lc_half TYPE f VALUE '0.5'.

    rt_px = zeros( 64 ).
    APPEND 1 TO rt_px.
    LOOP AT it_px ASSIGNING FIELD-SYMBOL(<lv_px>) TO 64.
      APPEND lv_value TO lt_t.
      IF <lv_px> > 0.
        lv_idx = sy-tabix - 1.
        lv_x = lv_idx MOD 8.
        lv_y = lv_idx DIV 8.
        lv_x0 = nmin( val1 = lv_x0 val2 = lv_x ).
        lv_x1 = nmax( val1 = lv_x1 val2 = lv_x ).
        lv_y0 = nmin( val1 = lv_y0 val2 = lv_y ).
        lv_y1 = nmax( val1 = lv_y1 val2 = lv_y ).
      ENDIF.
    ENDLOOP.
    IF lv_x1 < lv_x0.
      RETURN.                              "empty drawing
    ENDIF.

    lv_sw = lv_x1 - lv_x0 + 1.
    lv_sh = lv_y1 - lv_y0 + 1.
    IF lv_sw > lv_sh.
      lv_tw = 5.
      lv_th = lv_sh * 5 / lv_sw.           "integer target: the result is rounded
      lv_th = nmax( val1 = 3 val2 = nmin( val1 = 8 val2 = lv_th ) ).
    ELSE.
      lv_th = 8.
      lv_tw = lv_sw * 8 / lv_sh.
      lv_tw = nmax( val1 = 1 val2 = nmin( val1 = 5 val2 = lv_tw ) ).
    ENDIF.
    lv_ox = ( 9 - lv_tw ) DIV 2.
    lv_oy = ( 8 - lv_th ) DIV 2.

    DO lv_th TIMES.                        "stretch with bilinear interpolation
      lv_y = sy-index - 1.
      lv_gy = 0.
      IF lv_th > 1.
        lv_gy = lv_y * ( lv_sh - 1 ).
        lv_gy = lv_gy / ( lv_th - 1 ).
      ENDIF.
      lv_gy = lv_y0 + lv_gy.
      lv_iy = floor( lv_gy ).
      lv_fy = lv_gy - lv_iy.
      lv_iy2 = nmin( val1 = lv_y1 val2 = lv_iy + 1 ).
      DO lv_tw TIMES.
        lv_x = sy-index - 1.
        lv_gx = 0.
        IF lv_tw > 1.
          lv_gx = lv_x * ( lv_sw - 1 ).
          lv_gx = lv_gx / ( lv_tw - 1 ).
        ENDIF.
        lv_gx = lv_x0 + lv_gx.
        lv_ix = floor( lv_gx ).
        lv_fx = lv_gx - lv_ix.
        lv_ix2 = nmin( val1 = lv_x1 val2 = lv_ix + 1 ).
        lv_value = ( 1 - lv_fx ) * ( 1 - lv_fy ) * it_px[ lv_iy * 8 + lv_ix + 1 ]
                 + lv_fx * ( 1 - lv_fy ) * it_px[ lv_iy * 8 + lv_ix2 + 1 ]
                 + ( 1 - lv_fx ) * lv_fy * it_px[ lv_iy2 * 8 + lv_ix + 1 ]
                 + lv_fx * lv_fy * it_px[ lv_iy2 * 8 + lv_ix2 + 1 ].
        lv_idx = ( lv_oy + lv_y ) * 8 + lv_ox + lv_x + 1.
        lt_t[ lv_idx ] = lv_value.
      ENDDO.
    ENDDO.

    DO 64 TIMES.                           "soften the edges
      lv_idx = sy-index.
      lv_x = ( lv_idx - 1 ) MOD 8.
      lv_y = ( lv_idx - 1 ) DIV 8.
      lv_near = 0.
      IF lv_x > 0.
        lv_near = lv_near + lt_t[ lv_idx - 1 ].
      ENDIF.
      IF lv_x < 7.
        lv_near = lv_near + lt_t[ lv_idx + 1 ].
      ENDIF.
      IF lv_y > 0.
        lv_near = lv_near + lt_t[ lv_idx - 8 ].
      ENDIF.
      IF lv_y < 7.
        lv_near = lv_near + lt_t[ lv_idx + 8 ].
      ENDIF.
      lv_value = lt_t[ lv_idx ] + lc_blur * lv_near.
      lv_value = lv_value + lc_half.
      rt_px[ lv_idx ] = nmin( val1 = 8 val2 = floor( lv_value ) ).
    ENDDO.
  ENDMETHOD.

  METHOD thin.
    "Turn a training digit into a "mouse drawing": a line 1 cell thick (Zhang-Suen)
    DATA: lt_b TYPE ty_vec,                "10 x 10 grid with an empty frame
          lt_n TYPE ty_vec,                "8 neighbours clockwise from the top
          lt_shift TYPE ty_vec,
          lt_del TYPE ty_vec,
          lv_idx TYPE i, lv_pos TYPE i, lv_phase TYPE i,
          lv_count TYPE i, lv_turns TYPE i, lv_prev TYPE i,
          lv_keep TYPE abap_bool, lv_changed TYPE abap_bool.

    APPEND: -10 TO lt_shift, -9 TO lt_shift, 1 TO lt_shift, 11 TO lt_shift,
            10 TO lt_shift, 9 TO lt_shift, -1 TO lt_shift, -11 TO lt_shift.
    lt_b = zeros( 100 ).
    LOOP AT it_px ASSIGNING FIELD-SYMBOL(<lv_px>) TO 64.
      IF <lv_px> >= 4.
        lv_idx = sy-tabix - 1.
        lv_pos = ( lv_idx DIV 8 + 1 ) * 10 + lv_idx MOD 8 + 2.
        lt_b[ lv_pos ] = 1.
      ENDIF.
    ENDLOOP.

    lv_changed = abap_true.
    WHILE lv_changed = abap_true.
      lv_changed = abap_false.
      DO 2 TIMES.
        lv_phase = sy-index.
        CLEAR lt_del.
        LOOP AT lt_b ASSIGNING FIELD-SYMBOL(<lv_b>) WHERE table_line = 1.
          lv_pos = sy-tabix.
          CLEAR: lt_n, lv_count, lv_turns.
          LOOP AT lt_shift ASSIGNING FIELD-SYMBOL(<lv_shift>).
            lv_idx = lv_pos + <lv_shift>.
            READ TABLE lt_b INDEX lv_idx ASSIGNING FIELD-SYMBOL(<lv_near>).
            APPEND <lv_near> TO lt_n.
            lv_count = lv_count + <lv_near>.
          ENDLOOP.
          IF lv_count <= 1 OR lv_count >= 7.
            CONTINUE.
          ENDIF.
          lv_prev = lt_n[ 8 ].
          LOOP AT lt_n ASSIGNING FIELD-SYMBOL(<lv_n>).
            IF lv_prev = 0 AND <lv_n> = 1.
              lv_turns = lv_turns + 1.
            ENDIF.
            lv_prev = <lv_n>.
          ENDLOOP.
          IF lv_turns <> 1.
            CONTINUE.
          ENDIF.
          lv_keep = abap_false.            "1 = top, 3 = right, 5 = bottom, 7 = left
          IF lv_phase = 1.
            IF lt_n[ 3 ] = 1 AND lt_n[ 5 ] = 1 AND ( lt_n[ 1 ] = 1 OR lt_n[ 7 ] = 1 ).
              lv_keep = abap_true.
            ENDIF.
          ELSE.
            IF lt_n[ 1 ] = 1 AND lt_n[ 7 ] = 1 AND ( lt_n[ 3 ] = 1 OR lt_n[ 5 ] = 1 ).
              lv_keep = abap_true.
            ENDIF.
          ENDIF.
          IF lv_keep = abap_false.
            APPEND lv_pos TO lt_del.
          ENDIF.
        ENDLOOP.
        LOOP AT lt_del INTO lv_pos.
          lt_b[ lv_pos ] = 0.
          lv_changed = abap_true.
        ENDLOOP.
      ENDDO.
    ENDWHILE.

    DO 64 TIMES.
      lv_idx = sy-index - 1.
      lv_pos = ( lv_idx DIV 8 + 1 ) * 10 + lv_idx MOD 8 + 2.
      APPEND lt_b[ lv_pos ] * 9 TO rt_px.
    ENDDO.
  ENDMETHOD.

  METHOD small.
    "Shrink the drawing to 6 x 6 cells
    DATA: lv_idx TYPE i, lv_x TYPE i, lv_y TYPE i.
    rt_px = zeros( 64 ).
    LOOP AT it_px ASSIGNING FIELD-SYMBOL(<lv_px>) WHERE table_line <> 0.
      lv_idx = sy-tabix - 1.
      lv_y = ( lv_idx DIV 8 ) * 5 / 7.     "integer target: the result is rounded
      lv_x = ( lv_idx MOD 8 ) * 5 / 7.
      rt_px[ lv_y * 8 + lv_x + 1 ] = 9.
    ENDLOOP.
  ENDMETHOD.

  METHOD zeros.
    DO iv_count TIMES.
      APPEND 0 TO rt_vec.
    ENDDO.
  ENDMETHOD.
ENDCLASS.
