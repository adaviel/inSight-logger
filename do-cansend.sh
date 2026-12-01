#!/bin/sh

# script to send common CANBUS data requests to ReLIon InSight battery

# alias cansend='echo' # uncomment for testing

# IDs in the battery string are numbered 1,2,3 etc. with leading zeroes, starting at
# the "CANBUS In" connector of the battery nearest the controller

ID='001'  # battery ID

IF=can0
US=100000 # microsleep
S=3  # sleep

while [ 1 ] ; do
  date
  for ID in 001 002 003 004 ; do 
    for OP in  0a 0d 1c 1b 10 14 15 18 19 17 0c ; do # current, SOC, static values
      cansend $IF $ID#$OP.81.01.00.00
      usleep $US
    done
  done
#  echo done static
  for ((i=0;i<10;i++)) ; do
    for OP in 0a 08 09 1e 0b 0d 2a 24 25 3e 3f ; do
      cansend $IF $ID#$OP.81.01.00.00
      usleep $US
    done
  done
  sleep $S
done

