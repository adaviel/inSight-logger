# inSight-logger
CANBUS data logger for RELiON's InSight Batteries

The InSight series of LiFePO4 batteries include a pair of connectors designed to daisy-chain CANBUS between a set of batteries connected electrically in parallel. RELiON sell a "fuel gauge" which connects to this chain and displays a few parameters such as the total percentage state of charge and the total remaining capacity in Ah.

There are many more parameters available, some documented by RELiON and others given by the Smart Battery Data Specification available from the Smart Battery System Implementers Forum (https://sbs-forum.org/)

Some of these parameters are broadcast at regular intervals by the batteries. Others are generated in response to CANBUS commands.

This project includes scripts to send and receive data using the Linux "cansend" and "candump" commands, and to parse and display the data in a terminal window.
