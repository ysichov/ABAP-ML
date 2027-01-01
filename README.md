# ABAP-ML

**Machine learning from zero, in plain ABAP.**

Two small programs that learn from examples inside an SAP system. No Python, no GPU, no
cloud, no libraries: only internal tables, `LOOP AT` and a few additions.

This page is written for people who have never touched machine learning. You need to read a
little ABAP and to add, subtract and multiply small numbers. Nothing else.

| Program | What it learns | Size of the model |
|---|---|---|
| `Z_SIMPLIEST` | To tell X from any other picture of 3x3 cells | 10 numbers |
| `Z_DIGITS` | To read handwritten digits of 8x8 cells | 650 numbers |

## Contents

1. [The idea in one minute](#1-the-idea-in-one-minute)
2. [Install and start](#2-install-and-start)
3. [Z_SIMPLIEST: one neuron, by hand](#3-z_simpliest-one-neuron-by-hand)
4. [Z_DIGITS: ten neurons read digits](#4-z_digits-ten-neurons-read-digits)
5. [Where to look in the code](#5-where-to-look-in-the-code)
6. [Exercises](#6-exercises)
7. [Dictionary](#7-dictionary)
8. [Questions beginners ask](#8-questions-beginners-ask)
9. [TODO](#9-todo)

---

## 1. The idea in one minute

**Ordinary programming:** you know the rule and write it down.

```abap
IF amount > 1000.
  discount = 10.
ENDIF.
```

**Machine learning:** you do not know the rule, but you have examples with correct answers.
Try to write an `IF` that recognizes a handwritten 7. People write it in a thousand ways, so
there is no good `IF`. But it is easy to collect pictures and sign them: "this is 7, this is 2".

The program then does this:

1. Look at an example and guess the answer.
2. Compare the guess with the correct answer.
3. If the guess is wrong, change some numbers a little.
4. Repeat with the next example.

These numbers are called **weights**. The weights are everything the model knows. Training
changes the weights, not the code. That is the whole secret, and the rest of this page is details.

## 2. Install and start

**You need**

- an SAP system with ABAP 7.40 or later (the code uses inline declarations and table expressions);
- SAP GUI for Windows, because the programs open an HTML window;
- [abapGit](https://abapgit.org) and the right to create programs.

**Install**

1. Start abapGit and add a new online repository: `https://github.com/ysichov/ABAP-ML`
2. Choose a package for it, for example a new local package `$ABAP_ML`.
3. Press *Pull* and activate the objects.

**Start**

1. Open transaction `SE38` and run `Z_SIMPLIEST`.
2. You see a selection screen with one button. Press the button, or just press Enter.
3. A window with the model opens.

The model lives only while the window is open. Nothing is saved in the database, so you can
experiment freely: open the window again and you have a new, empty model.

---

## 3. Z_SIMPLIEST: one neuron, by hand

### The task

This is X on a grid of 3x3 cells. `1` is a filled cell, `0` is an empty one:

```
1 0 1
0 1 0
1 0 1
```

In the code it is written in one line, row after row: `101010101`.

The model must answer one question about any picture: **is it X or not?**

### What is inside

The model is 10 numbers:

- **9 weights**, one for each cell. A weight says what a filled cell means:
  a plus is "looks like X", a minus is "does not look like X".
- **1 bias**, a number that is always added. It sets how strict the model is.

To answer, the model calculates a **score**:

```
score = cell1 * weight1 + cell2 * weight2 + ... + cell9 * weight9 + bias
```

In this formula a filled cell counts as **1** and an empty cell as **-1**.
An empty cell is information too: X must have empty cells in certain places.

- The score is above 0: the answer is **X**.
- The score is 0 or below: the answer is **not X**.

This little calculator is called a **neuron**. The version used here, a *perceptron*, was
invented in the 1950s.

### The examples it learns from

There are 10 pictures in `Z_SIMPLIEST_DATA`: X itself and 9 pictures that differ from it in
exactly one cell. These are the hardest cases. If the model can tell X from its closest
look-alikes, it can tell X from everything else.

### How it learns

One rule:

> If the answer is correct, do nothing.
> If X was not recognized, **add** the picture to the weights and 1 to the bias.
> If something else was taken for X, **subtract** the picture from the weights and 1 from the bias.

### The first steps on paper

At the start all weights and the bias are 0. The model knows nothing.

**Step 1. Show X.**

The score is 0, so the answer is "not X". **Wrong.** Add the picture to the weights:

```
weights:   1 -1  1        bias: 1
          -1  1 -1
           1 -1  1
```

Now the weights look exactly like X.

**Step 2. Show X without its top left corner** (`001010101`).

Eight cells agree with the weights and give +8. The missing corner gives -1. The bias gives +1:

```
score = 8 - 1 + 1 = 8
```

The score is above 0, so the answer is "X". **Wrong again.** Subtract the picture:

```
weights:   2  0  0        bias: 0
           0  0  0
           0  0  0
```

Look what happened. The eight equal cells cancelled out. What is left is the one cell where
the two pictures differ. Nobody told the model "check the corner". **It found this from its
own mistakes.**

**Step 3. Show X again.**

The score is 2, the answer is "X". **Correct**, so nothing changes.

The program shows X before each of the nine other pictures, so one pass is 18 answers.

### All the training

One **pass** means that the model has seen all the examples once. It is one press of the button
"Training pass".

| Pass | Errors out of 18 | Weights after the pass | Bias |
|---|---|---|---|
| 1 | 16 | all 0 | -2 |
| 2 | 16 | all 0 | -4 |
| 3 | 16 | all 0 | -6 |
| 4 | 17 | a copy of X | -7 |
| 5 | 0 | a copy of X | -7 |

This table surprises everybody. For three passes the model seems to learn nothing: the weights
move during a pass and return to 0 at the end. But watch the bias: it goes down by 2 each time,
so the model becomes stricter. When it is strict enough, everything falls into place.

**Lesson:** errors do not have to go down smoothly. Sometimes a model looks stuck right before
it starts to work.

### The trained model

```
weights:   1 -1  1        bias: -7
          -1  1 -1
           1 -1  1
```

| Picture | Calculation | Score | Answer |
|---|---|---|---|
| X | 9 cells agree: 9 - 7 | 2 | X |
| X with one wrong cell | 8 agree, 1 does not: 8 - 1 - 7 | 0 | not X |
| All cells filled | 5 agree, 4 do not: 5 - 4 - 7 | -6 | not X |
| All cells empty | 4 agree, 5 do not: 4 - 5 - 7 | -8 | not X |

A 3x3 grid has 512 possible pictures. The model saw only 10 of them and answers correctly for
**all 512**. Giving correct answers for pictures it has never seen is called **generalization**,
and it is the reason why machine learning is useful at all.

### What to do in the window

1. Look at the empty model: all weights are 0, and even X is "not X".
2. Press **Training pass** five times. Watch the bias and the History table.
3. Click cells of the big picture. The score and the answer change immediately.
4. Press **Reset model** and do it again, now with this page beside you.

---

## 4. Z_DIGITS: ten neurons read digits

The same idea, only bigger. If you understood `Z_SIMPLIEST`, you already know most of it.

### What changes

| | `Z_SIMPLIEST` | `Z_DIGITS` |
|---|---|---|
| Picture | 3x3 = 9 cells | 8x8 = 64 cells |
| A cell | filled or empty | shade from 0 (white) to 8 (black) |
| Answers | X or not X | a digit from 0 to 9 |
| Neurons | 1 | 10, one per digit |
| Weights | 9 + bias | 10 x (64 + bias) = 650 |
| Examples | 10 | 1797 |

### What the data looks like

One example is a line of 65 characters in `Z_DIGITS_DATA`: 64 shades and, at the end, the
correct digit. Here is one of them, cut into rows of 8. The digit is a 7:

```
0 0 1 6 6 6 4 1
0 0 4 7 6 6 8 2
0 0 6 4 0 4 5 0
0 0 8 1 1 7 1 0
0 0 1 0 6 3 0 0
0 0 0 2 6 0 0 0
0 0 0 6 4 0 0 0
0 0 1 7 1 0 0 0
```

The model never "sees" a picture. It sees these 64 numbers.

### How ten neurons choose one answer

Each digit has its own set of weights. Each set calculates its own score for the same picture,
and **the highest score wins**. It is a competition: "I am the 0, I give -18401 points",
"I am the 7, I give 29602 points". The answer is 7.

### How it learns

Again, only mistakes change the weights. Suppose the picture is a 7 and the model says 2:

- add the picture to the weights of the **7**, so that next time it scores more;
- subtract the picture from the weights of the **2**, so that next time it scores less;
- do not touch the other eight digits.

### One improvement: the average

The last examples pull the weights in their own direction, and the result depends on who came last.
So the model remembers its weights after every example and uses the **average** of them all.
It is like judging a student by the whole year and not by the last day.
This is called an **averaged perceptron**.

(The program multiplies the average by 10 and rounds it, to work with whole numbers. That is why
the scores on the screen are so large. Only their order matters.)

### Training and exam are different pictures

- **1437** pictures are for training.
- **360** pictures are for the exam. The model never learns from them.

Why? A student who has seen the exam questions in advance can learn the answers by heart and
understand nothing. Only new questions show what was really learned.

### The results

With the checkbox "Also train on mouse-style drawings" switched on, as it is at the start:

| Passes | Errors in training, out of 5748 | Exam, correct out of 360 |
|---|---|---|
| 0, empty model | - | 44 (12.2%) |
| 1 | 1490 | 332 (92.2%) |
| 2 | 1325 | 338 (93.9%) |
| 3 | 1269 | 338 (93.9%) |

The empty model gets 44 because all its scores are equal, and then it always answers 0.
There are 44 zeros in the exam. Random guessing would give about 36.

With the checkbox switched off:

| Passes | Errors in training, out of 1437 | Exam, correct out of 360 |
|---|---|---|
| 1 | 315 | 334 (92.8%) |
| 2 | 152 | 336 (93.3%) |
| 3 | 110 | 339 (94.2%) |
| 8 | 76 | 340 (94.4%) |

Look at the second table. Errors in training fall from 315 to 76, but the exam hardly moves.
The model gets better at the pictures it already knows, not at new ones. When this goes too far,
it is called **overfitting**: learning by heart instead of understanding.

Also do not take 338 against 340 too seriously. It is two pictures out of 360.

### Why train on mouse-style drawings?

The digits in the data are soft and thick, as if scanned from paper. A line drawn with the mouse is
thin and sharp. For a person it is the same 7, for the model these are different numbers.

So each training picture gets three extra versions that look like mouse drawings: a bold one, a
thin one and a small one. 1437 pictures become 5748. Making new examples from old ones is called
**data augmentation**.

Your own drawing is also prepared before the model sees it: it is stretched to the usual size,
moved to the usual place and softened a little. The prepared picture is shown under "Image".

### What to do in the window

| Button | What it does |
|---|---|
| Training pass | Shows all training examples once. The first time it also prepares the extra pictures, so it takes longer |
| Start exam | Plays the exam picture by picture |
| Next digit | One exam picture |
| Run to the end | The whole exam at once |
| Reset model | Forgets everything |
| Evaluate | Reads the digit you drew |
| Clear | Cleans the drawing |

Draw with the left mouse button, erase with the right one.

Try this:

1. Press **Run to the end** before any training. The empty model gets 44 of 360.
2. Press **Training pass**, then **Run to the end** again.
3. Draw a digit and press **Evaluate**.
4. Click another digit in the list of scores and see why it lost.

How to read the screen:

- **Scores:** blue is above zero, red is below. The longest blue bar wins.
- **Why score:** each cell is *shade x weight*. Blue cells voted for the digit, red cells against it.
- **Model weights:** what each digit wants to see. Blue is "there should be ink here", red is
  "there should be no ink here". Find the red middle of the 0: a zero has a hole there.
- **Answers:** a row is the correct digit, a column is the answer. Green cells are correct answers,
  red ones show which digits are mixed up. This table is called a **confusion matrix**.
- **Exam mistakes:** `8 → 3` means that it was an 8 and the model said 3.
  Some of them are hard even for a person.

---

## 5. Where to look in the code

Every example is a main program and three includes:

| Object | Contents |
|---|---|
| `Z_<NAME>` | Main program: selection screen and start |
| `Z_<NAME>_DATA` | Examples with correct answers, stored in the code |
| `Z_<NAME>_ML` | **The model. Start here** |
| `Z_<NAME>_UI` | The window: HTML, colors, buttons. No learning here |

All calculations of the models are in ABAP. HTML and JS only show the results.

**Read `Z_SIMPLIEST_ML` first.** It is less than 100 lines. Read the methods in this order:

| Method | Question it answers |
|---|---|
| `pixel` | Is the cell filled (1) or empty (-1)? |
| `score` | How many points does the picture get? |
| `is_x` | Is the score above 0? |
| `learn` | What to change after a mistake? |
| `train` | In what order are the examples shown? |

The heart of the program is this line from `learn`:

```abap
<lv_weight> = <lv_weight> + lv_sign * pixel( iv_px = is_sample-px iv_index = sy-tabix ).
```

`lv_sign` is 1 for "add the picture" and -1 for "subtract the picture". All the learning is here.

**Then read `Z_DIGITS_ML`:**

| Method | What it does |
|---|---|
| `scores` | Ten scores, one per digit |
| `best` | The digit with the highest score |
| `shift` | Adds or subtracts a picture, the same idea as in `learn` |
| `train` | One pass and the average of the weights |
| `take_exam` | Answers for the 360 exam pictures |
| `norm_draw` | Prepares a drawing for the model |
| `thin`, `small` | Make the extra training pictures |

You can skip `norm_draw`, `thin` and `small` at first. They work with pictures, not with learning.

Put a breakpoint in `learn`, press "Training pass" and watch `mt_weights` in the debugger.
It explains more than any text.

---

## 6. Exercises

Use paper first, the program second. Answers are hidden below each question.

**1.** The model is trained. What score does a plus sign get?

```
0 1 0
1 1 1
0 1 0
```

<details>
<summary>Answer</summary>

Only the middle cell agrees with X: +1. The other 8 cells do not: -8. The bias is -7.
The score is 1 - 8 - 7 = **-14**, so it is not X.

</details>

**2.** Why does the trained model need a bias of -7? What would happen with a bias of 0?

<details>
<summary>Answer</summary>

Without the bias, X with one wrong cell would get 8 - 1 = 7 points. This is above 0, so the model
would call it X. The bias moves the border so that only a full match is enough.

</details>

**3.** Teach `Z_SIMPLIEST` the letter O instead of X: `111101111`.

<details>
<summary>Hint</summary>

Change only `Z_SIMPLIEST_DATA`. Put O in the first line with `is_x = abap_true`. Then write nine
pictures that differ from O in one cell. Do not touch the model. After five passes the weights
will be a copy of O. Only the words "X" on the screen will be wrong.

You changed what the program does without changing its logic. This is machine learning.

</details>

**4.** Leave only two examples in `Z_SIMPLIEST_DATA`: X and one other picture. Train the model until it
makes no errors, then click the cells. What goes wrong?

<details>
<summary>Answer</summary>

After a pass or two there are no more errors. But now the model takes 256 of the 512 possible
pictures for X, exactly half. It has no errors in training and is still bad. A model is only as good as its examples.

</details>

**5.** In `Z_DIGITS`, draw a 7 with a line across the middle, as many people in Europe do.
Does the model read it? If not, click the digit that won and look at the blue cells.

---

## 7. Dictionary

| Word | Simple meaning |
|---|---|
| Model | The weights and the formula that uses them |
| Weight | A number that says how important one cell is, for or against |
| Bias | A number that is always added; it sets how strict the model is |
| Score | The result of the formula |
| Neuron | One set of weights with its formula |
| Perceptron | A neuron that learns by the rule "change the weights only after a mistake" |
| Sample, example | One picture with its correct answer |
| Label | The correct answer of an example |
| Training | Showing examples and correcting the weights |
| Pass, epoch | All examples shown once |
| Test set, exam | Examples that the model has never learned from |
| Accuracy | The share of correct answers |
| Generalization | Correct answers for new examples |
| Overfitting | Learning the examples by heart |
| Augmentation | Making new examples from old ones |
| Confusion matrix | A table that shows which answers are mixed up |
| Inference | Using a trained model, without learning |

## 8. Questions beginners ask

**Is this real machine learning?**
Yes. It is one of the oldest and simplest kinds. The weights are found by the program from examples,
nobody writes them by hand.

**Is ChatGPT or Claude the same thing?**
They are far bigger and built differently, but the basic ideas are the same: numbers called weights,
multiplication and addition, and training that corrects the weights after errors. Here you can see
every number.

**Why ABAP? Python has libraries for this.**
For real work, use them. Here the goal is to understand. A library hides everything in one line;
here you can stop in the debugger at any addition.

**Can I use it in production?**
No, these are learning examples.

**Why does the model make mistakes in digits?**
Each digit has only one set of weights, a sort of average picture. But people write the same digit
in very different ways. Larger networks have layers of neurons between the picture and the answer
and can remember several ways of writing.

**I trained it more and it did not get better. Is something broken?**
No. This kind of model has reached its limit on this data, about 94%. To go further you need a
different model or more examples, not more passes.

**I get the same numbers every time. Is that normal?**
Yes. There is nothing random here: the same examples in the same order always give the same weights.

## 9. TODO

- `Z_TINY`: shrink the weights of the trained `Z_DIGITS` model (8, 4, 2, 1 bit per weight,
  then a choice from a small set of values) and show the model size in bytes next to its accuracy.
  Inspired by a 32-byte MNIST classifier: https://x.com/PrateekVJoshi/status/2137

## License

[MIT](LICENSE)
