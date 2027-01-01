*&---------------------------------------------------------------------*
*& Include Z_SIMPLIEST_DATA: training samples, 3x3 pixels row by row
*& X itself and the 9 pictures that differ from it in one cell
*&---------------------------------------------------------------------*
CLASS lcl_data DEFINITION.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_sample,
             px   TYPE string,             "9 characters 0/1
             is_x TYPE abap_bool,          "correct answer
           END OF ty_sample.
    TYPES ty_samples TYPE STANDARD TABLE OF ty_sample WITH DEFAULT KEY.
    CLASS-METHODS get RETURNING VALUE(rt_samples) TYPE ty_samples.
ENDCLASS.

CLASS lcl_data IMPLEMENTATION.
  METHOD get.
    rt_samples = VALUE #(
      ( px = `101010101` is_x = abap_true )
      ( px = `001010101` )
      ( px = `111010101` )
      ( px = `100010101` )
      ( px = `101110101` )
      ( px = `101000101` )
      ( px = `101011101` )
      ( px = `101010001` )
      ( px = `101010111` )
      ( px = `101010100` ) ).
  ENDMETHOD.
ENDCLASS.
