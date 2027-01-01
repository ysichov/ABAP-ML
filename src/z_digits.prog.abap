REPORT z_digits.
" Model exam on handwritten 8x8 digits: training and visualization in JS in a SAP GUI window
" Press Enter or the button on the selection screen to open the window

INCLUDE z_digits_data.
INCLUDE z_digits_ml.
INCLUDE z_digits_ui.

SELECTION-SCREEN PUSHBUTTON /1(30) b_open USER-COMMAND open.

INITIALIZATION.
  b_open = 'Open the exam'.

AT SELECTION-SCREEN OUTPUT.
  DATA gt_exclude TYPE STANDARD TABLE OF sy-ucomm.
  CLEAR gt_exclude.
  APPEND 'ONLI' TO gt_exclude.           "hide F8, start with Enter or the button
  CALL FUNCTION 'RS_SET_SELSCREEN_STATUS'
    EXPORTING p_status  = sy-pfkey
    TABLES    p_exclude = gt_exclude.

AT SELECTION-SCREEN.
  IF sy-ucomm IS INITIAL OR sy-ucomm = 'OPEN'.
    lcl_exam=>run( ).
  ENDIF.
