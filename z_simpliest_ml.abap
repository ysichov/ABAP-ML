*&---------------------------------------------------------------------*
*& Include Z_SIMPLIEST_ML: the model, one neuron (perceptron)
*& score = bias + sum( pixel * weight ), the answer is X when score > 0
*& a filled cell counts as 1, an empty one as -1
*&---------------------------------------------------------------------*
CLASS lcl_ml DEFINITION.
  PUBLIC SECTION.
    TYPES ty_vec TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    DATA mt_weights TYPE ty_vec READ-ONLY. "9 weights, one per pixel
    DATA mv_bias    TYPE i READ-ONLY.
    DATA mt_errors  TYPE ty_vec READ-ONLY. "errors in each training pass
    METHODS constructor.
    METHODS reset.
    METHODS train IMPORTING it_samples TYPE lcl_data=>ty_samples.
    METHODS score IMPORTING iv_px TYPE string RETURNING VALUE(rv_score) TYPE i.
    METHODS is_x IMPORTING iv_px TYPE string RETURNING VALUE(rv_is_x) TYPE abap_bool.
  PRIVATE SECTION.
    METHODS learn IMPORTING is_sample TYPE lcl_data=>ty_sample RETURNING VALUE(rv_error) TYPE i.
    METHODS pixel IMPORTING iv_px TYPE string iv_index TYPE i RETURNING VALUE(rv_value) TYPE i.
ENDCLASS.

CLASS lcl_ml IMPLEMENTATION.
  METHOD constructor.
    reset( ).
  ENDMETHOD.

  METHOD reset.
    CLEAR: mt_weights, mv_bias, mt_errors.
    DO 9 TIMES.
      APPEND 0 TO mt_weights.
    ENDDO.
  ENDMETHOD.

  METHOD train.
    "one pass: X is shown before every other picture, so both answers are trained equally
    DATA lv_errors TYPE i.
    LOOP AT it_samples INTO DATA(ls_x) WHERE is_x = abap_true.
      LOOP AT it_samples INTO DATA(ls_other) WHERE is_x = abap_false.
        lv_errors = lv_errors + learn( ls_x ).
        lv_errors = lv_errors + learn( ls_other ).
      ENDLOOP.
    ENDLOOP.
    APPEND lv_errors TO mt_errors.
  ENDMETHOD.

  METHOD learn.
    "after a wrong answer move the weights towards the correct one
    DATA lv_sign TYPE i VALUE -1.
    IF is_x( is_sample-px ) = is_sample-is_x.
      RETURN.
    ENDIF.
    IF is_sample-is_x = abap_true.
      lv_sign = 1.
    ENDIF.
    LOOP AT mt_weights ASSIGNING FIELD-SYMBOL(<lv_weight>).
      <lv_weight> = <lv_weight> + lv_sign * pixel( iv_px = is_sample-px iv_index = sy-tabix ).
    ENDLOOP.
    mv_bias = mv_bias + lv_sign.
    rv_error = 1.
  ENDMETHOD.

  METHOD score.
    rv_score = mv_bias.
    LOOP AT mt_weights INTO DATA(lv_weight).
      rv_score = rv_score + lv_weight * pixel( iv_px = iv_px iv_index = sy-tabix ).
    ENDLOOP.
  ENDMETHOD.

  METHOD is_x.
    IF score( iv_px ) > 0.
      rv_is_x = abap_true.
    ENDIF.
  ENDMETHOD.

  METHOD pixel.
    DATA lv_off TYPE i.
    lv_off = iv_index - 1.
    rv_value = -1.
    IF iv_px+lv_off(1) = '1'.
      rv_value = 1.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
