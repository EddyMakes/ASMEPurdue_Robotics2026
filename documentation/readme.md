# Documentation
This folder exists to store and serve documentation.
This file functions as a table of contents of a sort, and has information on our team documentation standards. Please read.

## Table of Contents
- Bot wiring
    - [Information on our power wiring methodology, and what CAN is](/documentation/wiring/wiring_doc.md)
    - [.drawio.png diagram for the entire bot wiring; power + signals](/documentation/wiring/electronics_master.drawio.png)
- ROS 
    - ROS methodology document (to be made)
    - ROS diagram (to be made)
- Components
    - REV Throughbore Encoders
      - Overview + Useful links (to be made)
      - Datasheet: [V1](/documentation/components/REV/Throughbore%20Encoders/datasheet_rev-tbe-v1.pdf), [V2](/documentation/components/REV/Throughbore%20Encoders/datasheet_rev-throughbore-encoder-v2.pdf)
      - [Pinout image](/documentation/components/REV/Throughbore%20Encoders/pinout_rev-tbe-v1-v2.png). Pulled from REV documentation
      - REV Documentation (not great): [V1](https://docs.revrobotics.com/rev-crossover-products/sensors/tbe/v1), [V2](https://docs.revrobotics.com/rev-crossover-products/sensors/tbe)
    - [ODrive Micro Documentation](https://docs.odriverobotics.com/v/latest/hardware/micro-datasheet.html)
    - [REV Spark Max Documentation](https://docs.revrobotics.com/brushless/spark-max/overview)


## Standards

### Diagrams
All diagrams for prod- excluding, for example, ascii diagrams used for explanations- should be `.drawio.png` files. 

The `.drawio.png` file extension is important. It means that diagrams will behave like `.drawio` diagrams when edited in [draw.io's interfaces](https://app.diagrams.net/). At the same time, the .png extension tells draw.io that it should embed a png preview by default.
So, `.drawio.png` are chimeras- software thinks that it is a kinda weird `.png` file, and draw.io allows you to edit it as a diagram.

When editing a diagram, make sure you keep it in github. Either use the unofficial [VS Code extension](https://marketplace.visualstudio.com/items?itemName=hediet.vscode-drawio), or edit in the [web interface](https://app.diagrams.net/)- just select the file from this github repo. If you use the web interface, make sure you select the correct branch. 