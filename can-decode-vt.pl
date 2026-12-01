#!/usr/bin/perl
#
# utility to decode CANBUS messages from ReLion InSight batteries
# this version uses VT100 escape codes to update a compatible terminal window
#
# use "candump -t a can0 | ./can-decode-vt.pl"
#
use strict ;
use warnings ;

$| = 1 ; # flush
our %month = ('Jan',1,'Feb',2,'Mar',3,'Apr',4,'May',5,'Jun',6,'Jul',7,
  'Aug',8,'Sep',9,'Oct',10,'Nov',11,'Dec',12) ;
use Time::Local ;
# use Time::HiRes qw( gettimeofday usleep )  ;

our $id ;  our @data ; our $ltime='' ; our $t ; our $line ; our $lineno ;
our @data0 ; our @data2 ; our @data1 ;
our $cmd ;  our  $seq ; our $type ; our $src ;  my $batt ; my $d7 ;

our $toff = shift or $toff = 0 ;  # time offset
our $verbose = shift or $verbose = 0 ;
my $tseek = 0.3 ; # limit to seek second frame
my $Y = 6 ;  # reference Y position
my $X =  10 ; # reference X position for imaginary battery 0 
my $dx = 15 ; # column spacing
my $X0 = 2 ; # position for first column
my %offs ; my @v ; my $valid ; my $t0 ;
our $nbatts = 1 ;
my %current ; my $batti ; my $tcurrent ;
my %SOC ; my $aSOC ;

#Y positions offset from $Y
$offs{"Battery"} = -4 ; # header
$offs{"Time"} = -4 ;
$offs{"1C"} = -3 ; # serial no (static)
$offs{"1B"} = -2 ; # build date (static)
$offs{"Status"} = 0 ;
$offs{"Alarms"} = 1 ;
$offs{"SOC"} = 2 ; # pack state of charge
$offs{"0A"} = 3 ; # pack current
$offs{"08"} = 4 ; # temp
$offs{"09"} = 5 ; # pack volts
$offs{"0F"} = 6 ; # rem capacity
$offs{"AVG"} = 7 ; # average cell voltage
$offs{"17"} = 8 ; # cycle count
$offs{"10"} = 9 ; # full capacity (static)
$offs{"14"} = 11 ; # charge current (static)
$offs{"15"} = 12 ; # cell charge volts (static) 
$offs{"18"} = 13 ; # design capacity (static)
$offs{"19"} = 14 ; # cell  design voltage (static)
$offs{"0B"} = 15 ; # avg current
$offs{"0D"} = 16 ; # rel SOC
$offs{"0C"} = 17 ; # max error
$offs{"Error"} = 19 ;
$offs{"2A"} = 21 ; # pack current
$offs{"24"} = 22 ; # cell 1-7
$offs{"25"} = 23 ; # cell 8-14
$offs{"3E"} = 24 ; # cell 15
$offs{"3F"} = 25 ; # cell 16
$offs{"BC"} = 28 ;  # broadcast
$offs{"CMD"} = 29 ; # other commands
$offs{"tcurrent"} = 18 ; # total current
$offs{"aSOC"} = 18 ; # average SOC
$offs{"0E"} = 8 ; # abs. SOC (null)
$offs{"11"} = 9  ; # run time to empty (null)
$offs{"12"} = 12 ; # av. run time to empty (null)
$offs{"1E"} = 20 ; # rem. capacity (null)

my $esc7 = chr(0x1b).'7' ; # save cursor position
my $esc8 = chr(0x1b).'8' ; # restore cursor
my $erase = chr(0x1b).'[2J';
my $spaces = '                     ' ;
unless ($verbose) { print "$esc7$erase" ; }
foreach my $sig ('PIPE','TERM','INT','QUIT','ILL','HUP') { $SIG{$sig} = "clean" ; }


foreach my $i  (1..4) {
  &move($X + $i * $dx ,$Y+$offs{"Battery"}) ; print "Battery $i\n" ; 
}
&move($X0,$Y+$offs{"Status"}) ; print "Status\n" ; 
&move($X0,$Y+$offs{"Alarms"}) ; print "Alarms\n" ; 
&move($X0,$Y+$offs{"SOC"}) ; print "SOC\n" ;   # broadcast
# &move($X0,$Y+$offs{"BC"}) ; print "BC 67F\n" ; 
&move($X0,$Y+$offs{"08"}) ; print "Temperature\n" ; 
&move($X0,$Y+$offs{"09"}) ; print "Volts\n" ; 
&move($X0,$Y+$offs{"0A"}) ; print "Current\n" ;
&move($X0,$Y+$offs{"0B"}) ; print "Avg current\n" ;
&move($X0,$Y+$offs{"0C"}) ; print "Max error\n" ; 
&move($X0,$Y+$offs{"0D"}) ; print "Relative SOC\n" ; 
#&move($X0,$Y+$offs{"0E"}) ; print "Absolute SOC\n" ; 
&move($X0,$Y+$offs{"0F"}) ; print "Remaining capacity\n" ; 
&move($X0,$Y+$offs{"10"}) ; print "Full capacity\n" ; 
#&move($X0,$Y+$offs{"11"}) ; print "Run time\n" ; 
#&move($X0,$Y+$offs{"12"}) ; print "Average run time\n" ; 
&move($X0,$Y+$offs{"14"}) ; print "Charging current\n" ; 
&move($X0,$Y+$offs{"15"}) ; print "Charging voltage\n" ; 
&move($X0,$Y+$offs{"17"}) ; print "Cycle count\n" ; 
&move($X0,$Y+$offs{"18"}) ; print "Design capacity\n" ; 
&move($X0,$Y+$offs{"19"}) ; print "Design voltage\n" ; 
&move($X0,$Y+$offs{"1B"}) ; print "Build date\n" ; 
&move($X0,$Y+$offs{"1C"}) ; print "Serial No.\n" ; 
#&move($X0,$Y+$offs{"1E"}) ; print "remaining capacity\n" ;
#&move($X0,$Y+$offs{"24"}) ; print "Voltage 1-7\n" ;
#&move($X0,$Y+$offs{"25"}) ; print "Voltage 8-14\n" ;
&move($X0,$Y+$offs{"2A"}) ; print "Current\n" ;
#&move($X0,$Y+$offs{"3E"}) ; print "Cell 15 voltage\n" ; 
#&move($X0,$Y+$offs{"3F"}) ; print "Cell 16 voltage\n" ; 
&move($X0,$Y+$offs{"AVG"}) ; print "Cell avg voltage mV\n" ; 
&move($X0,$Y+$offs{"Error"}) ; print "Error\n" ;
#&move($X0,$Y+offs{"CMD"}) ; print "CMD\n" ; 
&move($X0,$Y+$offs{"tcurrent"}) ; print "Total current\n" ;
&move($X0+$dx*3,$Y+$offs{"aSOC"}) ; print "Avg SOC\n" ;

while (<STDIN>) {
  chomp ; $lineno++ ;
  s/[\s]+Length.*// ;
  if (/Triggerblock [\w]+ ([\w]+)[\s]+([\d]+)[\s]+([\d]+):([\d]+):([\d]+)(\.[\d]+) ([\w]+) ([\d]+)/) {
    print "# $_\n" ;
    print "# offset $toff\n" ;
    my $mon = $1 ; my $day = $2 ; my $h = $3 ; my $m = $4 ; my $s = $5 ; my $ds = $6 ; my $pm = $7 ; my $year = $8 ;
#    print "$mon $day  $h  $m  $s $ds $pm $year\n" ;
    $mon = $month{$mon} -1 ; 
    my $utime = timelocal($s,$m,$h,$day,$mon,$year-1900) ; $utime += $ds ;
    if ($pm eq 'pm' and $h < 12) { $utime += 60*60*12 ; } ; $utime += $toff ;
    my $ltime = localtime($utime) ;
#    print "$utime\t$ltime\n" ;
  }
  my $data ;
  &do_line($_) ;
    unless (defined ($cmd)) { next ; }
    if ($id eq '5FF') { # broadcast
      unless ($cmd eq '20' and $seq == 0x81 and $type eq '21') { next ; }
# also get d 8 33 01/2/4, d 8 30 01, d 8 32 01, d 8 31 02 
      $batt = hex($src) ;
      my $alarm1 = hex($data[4]) ;
      my $alarm2 = hex($data[5]) ;
      my $status = hex($data[6]) ;
      my $soc = hex($data[7]) ;
      my $sc = ' ' ; my $st = '' ;
      if ($status & 2) { $st = 'Charging' ; } # charging
      if ($status & 4) { $st = 'Discharging' ; } # discharging
      if ($status & 0x40) { $st = 'Full' ;} # full
      if ($status & 0x20) {  $st = 'Hot' ; } # hot
      if ($alarm1 or $alarm2) { $sc .= ' *' ; } 
      if ($alarm1 & 0x80)  { $sc .= ' Pack UVP' ; }
      if ($alarm1 & 0x40)  { $sc .= ' OTP chg' ; }
      if ($alarm1 & 0x20)  { $sc .= ' OTP dsg' ; }
      if ($alarm1 & 0x10)  { $sc .= ' OVL' ; }
      if ($alarm1 & 0x2)  { $sc .= ' Cell UVP' ; }
      if ($alarm1 & 0x1)  { $sc .= ' Cell OVP' ; }
      if ($alarm2 & 0x40)  { $sc .= ' ODC' ; }
      if ($alarm2 & 0x20)  { $sc .= ' Pack UVP' ; }
      if ($alarm2 & 0x10)  { $sc .= ' Cell UVP' ; }
      if ($alarm2 & 0x4)  { $sc .= ' Pack OVP' ; }
      if ($alarm2 & 0x2)  { $sc .= ' OTC' ; } 
      my $data = join(' ',@data) ;
      &move($X+$batt*$dx,$Y+$offs{"SOC"}) ; print substr("$soc %$spaces",0,$dx) ; 
      &move($X+$batt*$dx,$Y+$offs{"Status"}) ; print substr("$st$spaces",0,$dx) ; 
#      &move($X+$batt*$dx,$Y+$offs{"Alarms"}) ; print substr("$sc$spaces",0,$dx) ; 
      &move($X+$batt*$dx,$Y+$offs{"Alarms"}) ; print "$sc  " ; 
      if ($ltime) {
        &move(1,$Y+$offs{"Time"}) ; print "$ltime \n" ;
      }
    } elsif ($id eq '67F') { # broadcast
      unless ($cmd eq '60' and $seq == 0x81 and $type eq '21') { next ; }
      $batt = hex($src) ;
      my $bc0 = hex($data[6].$data[7]) ; my $bc1 = hex($data[6]) ; 
      my $bc2 = hex($data[7]) ; my $bc3 = hex($data[7].$data[6]) ;  
      if ($verbose) { print "$ltime 67F $line\n" ; }
#      &move($X+$batt*$dx,$Y+$offs{"BC"}) ; print  substr("$bc0 $bc1 $bc2 $bc3$spaces",0,$dx) ; 
    } elsif ($id eq '500') { # message
      $batt = hex($src) ;
      if ($cmd eq '08' and $seq == 0x81 and $type eq '01') {
# batt temperature unsigned int 1/10 Kelvin
        if ($verbose) { print "$ltime temperature $line\n" ; }
        $data = hex($data[5].$data[4]) ; $data /= 10 ;
        &move($X+$batt*$dx,$Y+$offs{"08"}) ; print substr("$data K$spaces",0,$dx) ; 
      } elsif ($cmd eq '09' and $seq == 0x81 and $type eq '01') {
# pack voltage unsigned int mV
        $data = hex($data[5].$data[4]) ; 
        if ($verbose) { print "$ltime volts  $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"09"}) ;  print substr("$data mV$spaces",0,$dx) ; 
      } elsif ($cmd eq '0A' and $seq == 0x81 and $type eq '01') {
# Current
        $data = unpack("s>", pack("H4",$data[5].$data[4]));  # convert as 16-bit signed integer
        if ($verbose) { print "$ltime current  $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"0A"}) ; print substr("$data mA$spaces",0,$dx) ;
        $current{$batt} = $data ; $tcurrent = 0 ;
        my $n = 0 ; foreach $batti (keys %current) {
          $tcurrent += $current{$batti} ;
        } 
        $tcurrent /= 1000 ; 
        &move($X+$dx,$Y+$offs{"tcurrent"}) ; print substr("$tcurrent A$spaces",0,$dx) ;
      } elsif ($cmd eq '0B' and $seq == 0x81 and $type eq '01') {
# Current rolling average
        $data = unpack("s>", pack("H4",$data[5].$data[4]));  # convert as 16-bit signed integer
        if ($verbose) { print "$ltime av current $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"0B"})  ; print substr("$data mA$spaces",0,$dx) ;
      } elsif ($cmd eq '0C' and $seq == 0x81 and $type eq '01') {
# margin of error
        $data = hex($data[5].$data[4]) ; 
        if ($verbose) { print "$ltime error $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"0C"})  ; print substr("$data % $spaces",0,$dx) ; 
      } elsif ($cmd eq '0D' and $seq == 0x81 and $type eq '01') {
# relative SOC unsigned int %
        if ($verbose) { print "$ltime SOC $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        &move($X+$batt*$dx,$Y+$offs{"0D"}) ; print substr("$data % $spaces",0,$dx) ; 
        $SOC{$batt} = $data ; $aSOC = 0 ; my $n = 0 ;
        foreach $batti (keys %SOC) {
          $aSOC += $SOC{$batti} ; $n++ ;
        } 
        $aSOC = sprintf("%.1f", $aSOC / $n) ;
if ($verbose) { print "batt $batt aSOC $aSOC\n" ; }

        &move($X+$dx*4,$Y+$offs{"aSOC"}) ; print "$aSOC %" ;
#      } elsif ($cmd eq '0E' and $seq == 0x81 and $type eq '01') {
## AbsoluteStateOfCharge
#        if ($verbose) { print "$ltime aSOC $line\n" ; }
#        $data = hex($data[5].$data[4]) ;
#        &move($X+$batt*$dx,$Y+$offs{"0E"}) ; print substr("$data % $spaces",0,$dx) ; 
      } elsif ($cmd eq '0F' and $seq == 0x81 and $type eq '01') {
# RemainingCapacity
        if ($verbose) { print "$ltime rcap $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        &move($X+$batt*$dx,$Y+$offs{"0F"}) ; print substr("$data mAh$spaces",0,$dx) ; 
      } elsif ($cmd eq '10' and $seq == 0x81 and $type eq '01') {
# full charge capacity  unsigned int mAh
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime capacity  $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"10"}) ; print substr("$data mAh$spaces",0,$dx) ; 
      } elsif ($cmd eq '11' and $seq == 0x81 and $type eq '01') {
# RunTimeToEmpty
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime runtime  $line\n" ; }
#        &move($X+$batt*$dx,$Y+$offs{"11"}) ; print substr("$data min$spaces",0,$dx) ; 
      } elsif ($cmd eq '12' and $seq == 0x81 and $type eq '01') {
# AvRunTimeToEmpty
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime avruntime  $line\n" ; }
#        &move($X+$batt*$dx,$Y+$offs{"12"}) ; print substr("$data min$spaces",0,$dx) ; 
      } elsif ($cmd eq '14' and $seq == 0x81 and $type eq '01') {
# charging current unsigned int mA
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime charge $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"14"}) ; print substr("$data mA$spaces",0,$dx) ; 
      } elsif ($cmd eq '15' and $seq == 0x81 and $type eq '01') {
# charging voltage  unsigned int mV
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime charg volts $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"15"})  ; print substr("$data mV$spaces",0,$dx) ; 
      } elsif ($cmd eq '17' and $seq == 0x81 and $type eq '01') {
# cycle count unssigned int
	if ($verbose) { print "$ltime cycle $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        &move($X+$batt*$dx,$Y+$offs{"17"}) ; print substr("$data$spaces",0,$dx) ; 
      } elsif ($cmd eq '18' and $seq == 0x81 and $type eq '01') {
# DesignCapacity
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime dcap $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"18"}) ; print substr("$data mAh$spaces",0,$dx) ; 
      } elsif ($cmd eq '19' and $seq == 0x81 and $type eq '01') {
# DesignVoltage
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime dvolt $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"19"}) ; print substr("$data mV$spaces",0,$dx) ; 
      } elsif ($cmd eq '1B' and $seq == 0x81 and $type eq '01') {
# manufacture date
        $data = hex($data[5].$data[4]) ;
        my $y = ($data >> 9) + 1980 ;
        my $m = ($data >> 5) & 0xf ;
        my $d = $data & 0x1f ;
        if ($verbose) { print "$ltime date $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"1B"}) ; print substr("$y-$m-$d$spaces",0,$dx) ; 
      } elsif ($cmd eq '1C' and $seq == 0x81 and $type eq '01') {
# serial number
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime SN $line\n" ; }
        &move($X+$batt*$dx,$Y+$offs{"1C"}) ; print substr("$data$spaces",0,$dx) ; 
#      } elsif ($cmd eq '1E' and $seq == 0x81 and $type eq '01') {
## remaining capacity  unsigned int mAh
#        $data = hex($data[5].$data[4]) ;
#        if ($verbose) { print "$ltime rcap0 $line\n" ; }
#        &move($X+$batt*$dx,$Y+$offs{"1E"}) ; print substr("$data mAh$spaces",0,$dx) ;
      } elsif ($cmd eq '24' and $seq == 0x01 and $type eq '02') {
# voltage block unsigned int value/1000 mV cell 1-7
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $v[1] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ;
        $valid = 1 ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '24') { last ; }
	  if (($t - $t0) > $tseek ) {
	    &move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $v[2] = hex($data[3].$d7) ;
        $v[3] = hex($data[5].$data[4]) ;
        $v[4] = hex($data[7].$data[6]) ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '24') { last ; }
	  if (($t - $t0) > $tseek ) {
	    move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        } 
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $v[5] = hex($data[4].$data[3]) ;
        $v[6] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '24') { last ; }
	  if (($t - $t0) > $tseek ) {
	    move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        $v[7] = hex($data[3].$d7) ;
        unless ($seq & 0x80) { print "$ltime bad seq $seq\n" ; $valid = 0 ; }
        if ($valid) {
#          &move($X+$batt*$dx,$Y+$offs{"24"}) ; print substr("$v[1] $v[2] $v[3] $v[4] $v[5] $v[6] $v[7] mV$spaces",0,$dx) ;
        }
      } elsif ($cmd eq '25' and $seq == 0x01 and $type eq '02') {
# voltage block unsigned int value/1000 mV cell 8-14
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $v[8] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ;
        $valid = 1 ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '25') { last ; }
	  if (($t - $t0) > $tseek ) {
	    move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage8-14 $line\n" ; }
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $v[9] = hex($data[3].$d7) ;
        $v[10] = hex($data[5].$data[4]) ;
        $v[11] = hex($data[7].$data[6]) ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '25') { last ; }
	  if (($t - $t0) > $tseek ) {
	    move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage8-14 $line\n" ; }
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $v[12] = hex($data[4].$data[3]) ;
        $v[13] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ; 
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '25') { last ; }
	  if (($t - $t0) > $tseek ) {
	    move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage8-14 $line\n" ; }
        $v[14] = hex($data[3].$d7) ;
        unless ($seq & 0x80) { print "$ltime bad seq $seq\n" ; $valid = 0 ; }
        if ($valid) {
#          &move($X+$batt*$dx,$Y+$offs{"25"}) ; print substr("$v[8] $v[9] $v[10] $v[11] $v[12] $v[13] $v[14] mV$spaces",0,$dx) ;
        }
      } elsif ($cmd eq '2A' and $seq == 0x01 and $type eq '02') {
# current block signed long 0-65535 mA
        $valid = 1 ; 
	if ($verbose) { print "$ltime Batt $batt current $line\n" ; }
        my $base = 65536 ;
        @data0 = @data ;
        $data =  hex($data[6].$data[7]) ;
        if ($data) { $data = $base - $data ; }
#        print "Batt $batt current $data\n" ;
        $data =  hex($data[6].$data[5]) ;
        if ($data) { $data = $base - $data ; }
#        print "Batt $batt current2 $data\n" ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;$lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '2A') { last ; }
	  if (($t - $t0) > $tseek ) {
	    &move($X + $dx,$Y+$offs{"Error"}) ; print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        unless ($seq & 0x80) { 
          print "$ltime bad seq $seq\n" ; $valid = 0 ; 
        }
        if ($verbose) { print "$ltime Batt $batt current $line\n" ; }
        unless (defined($data[7])) {
          move($X + $dx,$Y+$offs{"Error"}) ; print "Some data undefined\n" ; 
          next ;
        }
        $data = unpack("l>", pack("H8",$data[3].$data0[7].$data0[6].$data0[5])); # convert as 32-bit signed value
#	if ($verbose) { print "$ltime $data[3].$data0[7].$data0[6].$data0[5]\n" ; }
        if ($valid) {
          &move($X+$batt*$dx,$Y+$offs{"2A"}) ; print substr("$data mA$spaces",0,$dx) ;
          $current{$batt} = $data ; $tcurrent = 0 ;
          my $n = 0 ; foreach $batti (keys %current) {
            $tcurrent += $current{$batti} ;
          } 
          $tcurrent /= 1000 ; 
          &move($X+$dx,$Y+$offs{"tcurrent"}) ; print substr("$tcurrent A$spaces",0,$dx) ;
        }
      } elsif ($cmd eq '3E' and $seq == 0x81 and $type eq '01') {
# voltage unsigned int value/1000 mV cell 15
	if ($verbose) { print "$ltime cell 15 $line\n" ; }
        $v[15] = hex($data[5].$data[4]) ;
#        &move($X+$batt*$dx,$Y+$offs{"3E"}) ; print substr("$v[15] mV$spaces",0,$dx) ; 
      } elsif ($cmd eq '3F' and $seq == 0x81 and $type eq '01') {
# voltage unsigned int value/1000 mV cell 16
	if ($verbose) { print "$ltime cell 16 $line\n" ; }
        $v[16] = hex($data[5].$data[4]) ;
#        &move($X+$batt*$dx,$Y+$offs{"3F"}) ; print substr("$v[16] mV$spaces",0,$dx) ; 
        my $vmin = 10000 ; my $vmax = 0 ; my $vavg = 0 ;
        my $vdef = 1 ; 
        for (my $i=1;$i<=16;$i++) {
          unless (defined($v[$i])) {
            $vdef = 0 ; # not all volts are defined
            last ;
          }
          if ($v[$i] > $vmax) { $vmax = $v[$i] ; }
          if ($v[$i] < $vmin) { $vmin = $v[$i] ; }
          $vavg += $v[$i] ;
        }
        if ($vdef) {
          $vavg /= 16 ; $vavg = sprintf("%.1f",$vavg) ;
          my $vrange = sprintf("%.1f",($vmax-$vmin)/2) ; ;
          &move($X+$batt*$dx,$Y+$offs{"AVG"}) ; print substr("$vavg ~$vrange",0,$dx) ; 
        }
      } elsif ($type eq '0B') {
        &move($X+$dx,$Y+$offs{'Error'}) ; print "Communication failure $line$spaces" ;
      } elsif ($type eq '0C') {
        &move($X+$dx,$Y+$offs{"Error"}) ; print "Checksum error $line$spaces" ;
      } elsif ($seq == 0x81 and $type eq '01') {
        if ($verbose) { print "$ltime cmd $line\n" ; }
        $data = hex($data[5].$data[4]) ;
#        &move($X+$batt*$dx,$Y+$offs{"CMD"}) ; print substr("$cmd data $data$spaces",0,$dx) ; 
      }
    }
}
&clean ;
sub do_line {
  local $_ = shift ;
  s/[\s]+Length.*// ;
  if (/can0/) {
#    print "$_\n" ;
    if (/\(([\d\.]+)\)(.*)/) {
      $t = $1 ; $line = $2 ; my $ds = $t - int($t) ;
      my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime($t);
      $ltime = sprintf ("%4.4d-%2.2d-%2.2d_%2.2d:%2.2d:%2.1f",$year+1900,$mon+1,$mday,$hour,$min,$sec+$ds) ;
    } else {
      $line = $_ ;
      $t = 0 ;
      $ltime = $lineno ; # if no time, use line number
    }
    $line =~ tr/ / /s ;
    my @F = split(' ',$line) ;
    $id = $F[1] ; my $dlc =  $F[2] ; @data = @F[3..@F-1] ;
    $cmd = $data[0] ;
    if ($F[4]) { # keep Perl -W happy`
       $seq = hex($data[1]) ; $type = $data[2] ; $src = $data[3] ;
    }
# D0 command ID, D1 sequence, D2 command type, D3 source address, D4-n data
  }
}
sub move {
  my $x = shift ;
  my $y = shift ;
  if ($verbose) { 
    print "Move $x,$y >>" ;
    return ;
  }
  # move to VT100 screen position
  my $escyx = chr(0x1b).'[' ; my $H = 'H' ;
  print "$escyx$y;$x$H" ; 
}
sub break {
 return ;
} 
sub clean {
  unless ($verbose) { print "$esc8" ; }
}

sub pdata {
  my $id = $data[0] ;
  my $cmd = $data[2] ; my $seq = $data[3] ; my $type = $data[4] ; my $batt = $data[5] ;
  my %V ; my %SOC ; my $TV ; my $TI ; my %I ; my @v ;
  if ($id == 0x500) { # message
    my $data = $data[7]*256 + $data[6] ;
    if ($cmd == 9 and $seq == 0x81 and $type == 1) {
# pack voltage unsigned int mV
      print "$ltime Batt $batt $data mV\n" ; $V{$batt} = $data ;
    } elsif ($cmd == 8 and $seq == 0x81 and $type == 1) {
# batt temperature unsigned int 1/10 Kelvin
      $data /= 10 ;
      print "$ltime Batt $batt temperature $data K\n" ;
    } elsif ($cmd == 0x0D and $seq == 0x81 and $type == 1) {
# relative SOC unsigned int %
      print "$ltime Batt $batt relative SOC % $data\n" ; $SOC{$batt} = $data ;
      if ($batt eq $nbatts) {
        my $ASOC = 0 ;
        for (my $i=1;$i<=$nbatts;$i++) { $ASOC += $SOC{$i} ; }
        $ASOC = sprintf("%.1f",$ASOC/4) ;
        print "$ltime Average SOC $ASOC\n" ;
      }
    } elsif ($cmd == 0x10 and $seq == 0x81 and $type == 1) {
# full charge capacity  unsigned int mAh
      print "$ltime Batt $batt full capacity $data mAh\n" ;
    } elsif ($cmd == 0x1E and $seq == 0x81 and $type == 1) {
# remaining capacity  unsigned int mAh
      print "$ltime Batt $batt remaining capacity $data mAh\n" ;
    } elsif ($cmd == 0x14 and $seq == 0x81 and $type == 1) {
# charging current unsigned int mA
      print "$ltime Batt $batt charging current $data mA\n" ;
    } elsif ($cmd == 0x15 and $seq == 0x81 and $type == 1) {
# charging voltage  unsigned int mV
      print "$ltime Batt $batt charging voltage $data mV\n" ;
    } elsif ($cmd == 0x17 and $seq == 0x81 and $type == 1) {
# cycle count unssigned int
      print "$ltime Batt $batt cycle count $data\n" ;
    } elsif ($cmd == 0x1C and $seq == 0x81 and $type == 1) {
# serial no
      print "$ltime Batt $batt S/N $data\n" ;
    } elsif ($cmd == 0x18 and $seq == 0x81 and $type == 1) {
# design capacity
      print "$ltime Batt $batt design capacity $data\n" ;
    } elsif ($cmd == 0x0a and $seq == 0x81 and $type == 1) {
# current 16 bit avg
      print "$ltime Batt $batt current $data\n" ;
    } elsif ($cmd == 0x0b and $seq == 0x81 and $type == 1) {
# current 16 bit
      print "$ltime Batt $batt avg current $data\n" ;
    } elsif ($cmd == 0x0c and $seq == 0x81 and $type == 1) {
# error margin
      print "$ltime Batt $batt error margin $data\n" ;
    } elsif ($cmd == 0x19 and $seq == 0x81 and $type == 1) {
# design voltage
      print "$ltime Batt $batt design volt $data\n" ;
    } elsif ($cmd == 0x1B and $seq == 0x81 and $type == 1) {
# manufacture date
      my $y = ($data >> 9) + 1980 ;
      my $m = ($data >> 5) & 0xf ;
      my $d = $data & 0x1f ;
      print "$ltime Batt $batt Built $y-$m-$d\n" ;
    } elsif ($cmd == 0x3E and $seq == 0x81 and $type == 1) {
# voltage unsigned int value/1000 mV cell 15
      print "$ltime Batt $batt cell 15 $data mV\n" ;
    } elsif ($cmd == 0x3F and $seq == 0x81 and $type == 1) {
# voltage unsigned int value/1000 mV cell 16
      print "$ltime Batt $batt cell 16 $data mV\n" ;
    } elsif ($cmd == 0x2A and $seq == 0x82 and $type == 2) {
# current block signed long 0-65535 mA
      $batt = $data0[5]  ;
      $data = $data[5] * 2**24 + $data0[9] * 2**16 + $data0[8] * 2**8 + $data0[7]  ;
      if ($data[5] > 0xF0) { $data = $data - 2**32 ; }
      print "$ltime Batt $batt Current $data\n" ; $I{$batt} = $data ;
      if ($batt eq $nbatts) {
        $TI = $TV = 0 ;
        for (my $i=1;$i<=$nbatts;$i++) { $TI += $I{$i} ; $TV+= $V{$i} ; }
        $TV /= 4 ;
        print "$ltime Total Current $TI\n" ;
        print "$ltime Average Voltage $TV\n" ;
      }
    } elsif ($cmd == 0x24 and $seq == 0x84 and $type == 2) {
# voltage block unsigned int value/1000 mV cell 1-7
      $batt = $data2[5]  ;
      $v[1] = $data2[8] * 2**8 + $data2[7] ; $v[2] = $data1[5] * 2**8 + $data2[9] ;
      $v[3] = $data1[7] * 2**8 + $data1[6] ; $v[4] = $data1[9] * 2**8 + $data1[8] ;
      $v[5] = $data0[6] * 2**8 + $data0[5] ; $v[6] = $data0[8] * 2**8 + $data0[7] ;
      $v[7] = $data[5]  * 2**8 + $data0[9] ;
      print "$ltime Batt $batt cells 1-7  $v[1] $v[2] $v[3] $v[4] $v[5] $v[6] $v[7] mV\n" ;
    } elsif ($cmd == 0x25 and $seq == 0x84 and $type == 2) {
# voltage block unsigned int value/1000 mV cell 8-14
      $batt = $data2[5]  ;
      $v[1] = $data2[8] * 2**8 + $data2[7] ; $v[2] = $data1[5] * 2**8 + $data2[9] ;
      $v[3] = $data1[7] * 2**8 + $data1[6] ; $v[4] = $data1[9] * 2**8 + $data1[8] ;
      $v[5] = $data0[6] * 2**8 + $data0[5] ; $v[6] = $data0[8] * 2**8 + $data0[7] ;
      $v[7] = $data[5]  * 2**8 + $data0[9] ;
      print "$ltime Batt $batt cells 8-14 $v[1] $v[2] $v[3] $v[4] $v[5] $v[6] $v[7] mV\n" ;
    } elsif ($type == 0x0B) {
      print "$ltime Communication failure\n" ;
    } elsif ($type == 0x0C) {
      print "$ltime Checksum error\n" ;
    }
  } else {
    printf ("%s ID %3.3x\n", $ltime, $id) ;
  }
}

