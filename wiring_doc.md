# Rover wiring documentation
![Rover Wiring Diagram](rover_electronics_master.drawio.png)
Wiring diagram can be found in this directory. It is a drawio file and a png simultaneously- png can be downloaded and it will render as if it were a typical png, but drawio can also edit it in-place using github sign in, and commit changes. Please do that. 

Some of these explanations focus on our architecture and wiring, some are conceptual. CTRL-F is recommended- or just plug this into an LLM I guess.

## Explanation
### Power
This explanation is not completely, intentially. It exists to provide a rough explanation of the overall architecture. The diagram is, however, complete.

Power flows from sources, in this rough path:
```text
 __________________          ____________          ___________
|                  | -GND-> |            | -GND-> |           |
| Battery (1 or 2) |        | 2P Breaker |        | Contactor | ==> Components
|__________________| - +V-> |____________| - +V-> |___________|
```
Note that there are two kinds of protection on the sources: First they flow through a 2 pole breaker, and then they flow through a contactor. The contactor is for the  kill switch- the contactor being shut off kills ALL power, immediately. The 2P (two pole) breaker protects from overcurrent- if something is trying to draw more than 50A from a battery (like in the case of a short).

All of these are two pole- the breaker protects both gnd and +V, the contactor switches both. but that takes up a lot of space. So that's not how the components are wired- here is how the individual components are wired

```text
 ___________          ____________      _________      ___________
|           |        |            |    |         |    |           |
|           | - +V-> | +V  Busbar | -> | Breaker | -> |           |
|           |        |____________|    |_________|    |           |
| Contactor |         ____________                    | Component |
|           |        |            |                   |           |
|           | -GND-> | GND Busbar | ------ GND -----> |           |
|___________|        |____________|                   |___________|                

```

So every component receives GND at all times; but only if the contactor is active.

### CAN
We have a variety of signals bouncing around; the most finicky one is CAN. The wikipedia page is [largely unhelpful](https://en.wikipedia.org/wiki/CAN_bus).

For our purposes, here is a rough breakdown.

* CAN has a receive and a transmit channel, RX and TX—which is NOT how it behaves at a physical level, just a software level (between your microcontroller and the CAN transceiver chip).
* CAN has a 'topology'—it has a structure of chains, and end connectors.
  * CAN is weird, even if you stick to chaining, and don't have hubs. I will dive into more later.
  * Think of it as a highway with two directions—RX and TX. CAN Frames (think packets) are basically cars.
    * Cars (frames) can enter or exit at any stop (every node sees every message on the bus) \[1\].
    * If they hit the end, we need to turn them around safely so they don't hit the wall.
      * This is done with a $120\,\Omega$ termination resistor across `CANH` and `CANL` at both physical ends of the chain \[2\]. (Remember, `CANH` and `CANL` are not RX and TX; both wires work together to carry the exact same bit simultaneously)
  * In the real world, CAN is not a highway- it is a single string. You pluck in the center where you are, and the signals ripple down the line and pass through other CAN receivers
  * This makes it semiduplex- a single frame is transmitted at once, and that signal passes by everything on the chain
  * At the end, if you didn't have the resistor to terminate it; a portion of the signal would reflect and come back. That is why it is important to have a termination resistor.
* Also, CAN uses twisted pairs to eliminate noise. Here is how that works (if you are curious! differential signalling is neat. this section is unimportant but it makes me happy)
  * This is really unimportant. Feel free to skip
  * Okay! SO. CAN has two states: on (high) or off (low). It defaults to low, and in that state, both channels float at ~2.5V. When it is on, drives `CANH` up to $\approx 3.5\,\mathrm{V}$ and `CANL` down to $\approx 1.5\,\mathrm{V}$. 
    * That means that the difference between the two, $V_{\mathrm{diff}} = V_{\mathrm{CANH}} - V_{\mathrm{CANL}}$, is either $\approx 0\,\mathrm{V}$ when it is set to low, or $\approx 2\,\mathrm{V}$ when it is set to high
    * Because CAN uses a twisted pair (both wires are twisted together), we get a cool property: the wires receive the same noise. The noise is basically just added to each- so $V_{\mathrm{diff}} = (V_{\mathrm{CANH}} + V_{\mathrm{noise}}) - (V_{\mathrm{CANL}} + V_{\mathrm{noise}})$.
    * Following basic algebra, we get to $V_{\mathrm{diff}}= V_{\mathrm{CANH}} - V_{\mathrm{CANL}} + V_{\mathrm{noise}} - V_{\mathrm{noise}}$
    * And the noise cancels out. We either get a clean $2V$ or $0V$.

