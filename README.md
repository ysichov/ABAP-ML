# ABAP-ML

ABAP Machine Learning Examples

Small machine learning programs for SAP GUI. The models are written in plain ABAP,
without external libraries or services; HTML and JS are used only to show the results.

| Program | What it does |
|---|---|
| `Z_SIMPLIEST` | One neuron learns to recognize X in a 3x3 matrix |
| `Z_DIGITS` | Recognizes handwritten digits 8x8 |

## How the programs are organized

Each example is a main program and three includes:

| Include | Contents |
|---|---|
| `Z_<NAME>_DATA` | Training data, stored in the code |
| `Z_<NAME>_ML` | The model: training and scores |
| `Z_<NAME>_UI` | SAP GUI window and the HTML page |

Start the main program and press Enter or the button on the selection screen.

## Z_SIMPLIEST

The model has to tell X from every other 3x3 picture:

```
1 0 1
0 1 0
1 0 1
```

It is a single neuron with 9 weights, one per cell, and a bias:

```
score = bias + sum( pixel * weight )     filled cell = 1, empty cell = -1
```

The answer is X when the score is above 0.

**Training.** The samples are X and the 9 pictures that differ from it in one cell.
In one pass X is shown before each of the other pictures. After a wrong answer the
picture is added to the weights if it is X and subtracted if it is not. A correct
answer changes nothing.

Errors per pass, out of 18 answers: 16, 16, 16, 17, 0. After that the weights
are a copy of X, and the bias is -7:

```
 1 -1  1
-1  1 -1
 1 -1  1
```

X gets 9 - 7 = 2, a picture with one wrong cell gets 7 - 7 = 0, and every other picture
gets less. So of all 512 possible pictures only X is recognized as X.

**In the window:** "Training pass" runs one pass, "Reset model" clears the weights,
a click on a cell of the picture switches it and shows the new score.

## Z_DIGITS

An averaged perceptron with 10 x 65 weights: 64 pixels and a bias for each digit.
There are 1797 samples in the code: 1437 for training and 360 for the exam.

With the option to train on mouse-style drawings, which is on by default, the model gives
332 correct answers of 360 after the first training pass and 338 after the second.

The window shows the weights, the scores, the exam and its mistakes. You can also draw
a digit with the mouse and press "Evaluate".

## TODO

- `Z_TINY`: shrink the weights of the trained `Z_DIGITS` model (8, 4, 2, 1 bit per weight,
  then a choice from a small set of values) and show the model size in bytes next to its accuracy.
  Inspired by a 32-byte MNIST classifier: https://x.com/PrateekVJoshi/status/2137
