REPORT z_simpliest.
" The simplest model: one neuron learns to recognize X in a 3x3 matrix
" Press Enter or the button on the selection screen to open the window

INCLUDE z_simpliest_data.
INCLUDE z_simpliest_ml.
INCLUDE z_simpliest_ui.

SELECTION-SCREEN PUSHBUTTON /1(30) b_open USER-COMMAND open.

INITIALIZATION.
  b_open = 'Open the window'.

AT SELECTION-SCREEN.
  IF sy-ucomm IS INITIAL OR sy-ucomm = 'OPEN'.
    lcl_ui=>run( ).
  ENDIF.
