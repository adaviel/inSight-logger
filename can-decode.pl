#!/usr/bin/perl
#
# utility to decode CANBUS messages from ReLion InSight batteries
#
# use "candump -t a can0 | ./can-decode.pl"
# or "candump -t a can0 > data.asc  ; cat data.asc | ./can-decode.pl"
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

our $toff = shift or $toff = 0 ; # time offset if clock was skewed
our $verbose = shift or $verbose = 0 ;
my $tseek = 0.3 ; # time limit to seek second frame
my @v ; my $valid ; my $t0 ;
our $nbatts = 1 ;
my %current ; my $batti ; my $tcurrent ;
my %SOC ; my $aSOC ;

while (<STDIN>) {
  chomp ; $lineno++ ;
  s/[\s]+Length.*// ;
  if (/Triggerblock [\w]+ ([\w]+)[\s]+([\d]+)[\s]+([\d]+):([\d]+):([\d]+)(\.[\d]+) ([\w]+) ([\d]+)/) {
    print "# $_\n" ;
    print "# offset $toff\n" ;
    my $mon = $1 ; my $day = $2 ; my $h = $3 ; my $m = $4 ; my $s = $5 ; my $ds = $6 ;  my $pm = $7 ; my $year = $8 ;
    $mon = $month{$mon} -1 ; 
    my $utime = timelocal($s,$m,$h,$day,$mon,$year-1900) ; $utime += $ds ;
    if ($pm eq 'pm' and $h < 12) { $utime += 60*60*12 ; } ; $utime += $toff ;
    $ltime = localtime($utime) ;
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
      my $sc = ' ' ;
      if ($status & 2) { $sc = 'C' ; } # charging
      if ($status & 4) { $sc .= 'D' ; } # discharging
      if ($status & 0x40) { $sc .= 'F' ; } # full
      if ($status & 0x20) { $sc .= 'H' ; } # hot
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
      $data = join(' ',@data) ;
      print "$ltime Batt $batt SOC $soc % $sc\n" ;
    } elsif ($id eq '67F') { # broadcast
      unless ($cmd eq '60' and $seq == 0x81 and $type eq '21') { next ; }
      $batt = hex($src) ;
      my $bc0 = hex($data[6].$data[7]) ; my $bc1 = hex($data[6]) ;
      my $bc2 = hex($data[7]) ; my $bc3 = hex($data[7].$data[6]) ;  
      if ($verbose) { print "$ltime 67F $line\n" ; }
      print "$ltime Batt $batt 67F $bc0 $bc1 $bc2 $bc3\n" ;
    } elsif ($id eq '500') { # message
      $batt = hex($src) ;
      if ($cmd eq '08' and $seq == 0x81 and $type eq '01') {
# batt temperature unsigned int 1/10 Kelvin
        if ($verbose) { print "$ltime temperature $line\n" ; }
        $data = hex($data[5].$data[4]) ; $data /= 10 ;
        print "$ltime Batt $batt temperature $data K\n" ;
      } elsif ($cmd eq '09' and $seq == 0x81 and $type eq '01') {
# pack voltage unsigned int mV
        $data = hex($data[5].$data[4]) ; 
        if ($verbose) { print "$ltime volts  $line\n" ; }
        print "$ltime Batt $batt $data mV\n" ;
      } elsif ($cmd eq '0A' and $seq == 0x81 and $type eq '01') {
# Current
        $data = unpack("s>", pack("H4",$data[5].$data[4]));  # convert as 16-bit signed value
        if ($verbose) { print "$ltime current  $line\n" ; }
        print "$ltime Batt $batt $data mA\n" ;
        $current{$batt} = $data ; $tcurrent = 0 ;
        my $n = 0 ; foreach $batti (keys %current) {
          $tcurrent += $current{$batti} ;
        }
        $tcurrent /= 1000 ; # compute total current from all batteries
        print "$ltime Total current $tcurrent A\n" ;
      } elsif ($cmd eq '0B' and $seq == 0x81 and $type eq '01') {
# Current rolling average
        $data = unpack("s>", pack("H4",$data[5].$data[4]));  # convert as 16-bit signed value
        if ($verbose) { print "$ltime av current $line\n" ; }
        print "$ltime Batt $batt average $data mA\n" ;
      } elsif ($cmd eq '0C' and $seq == 0x81 and $type eq '01') {
# margin of error
        $data = hex($data[5].$data[4]) ; 
        if ($verbose) { print "$ltime error $line\n" ; }
        print "$ltime Batt $batt error $data %\n" ;
      } elsif ($cmd eq '0D' and $seq == 0x81 and $type eq '01') {
  # relative SOC unsigned int %
        if ($verbose) { print "$ltime SOC $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        print "$ltime Batt $batt relative SOC % $data\n" ;
        $SOC{$batt} = $data ; $aSOC = 0 ; my $n = 0 ; 
        foreach $batti (keys %SOC) { 
          $aSOC += $SOC{$batti} ; $n++ ;
        }
        $aSOC = sprintf("%.1f", $aSOC / $n) ; # compute average state of charge of all batteries  
      } elsif ($cmd eq '0E' and $seq == 0x81 and $type eq '01') {
# AbsoluteStateOfCharge
        if ($verbose) { print "$ltime aSOC $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        print "$ltime Batt $batt absolute SOC % $data\n" ;
      } elsif ($cmd eq '0F' and $seq == 0x81 and $type eq '01') {
# RemainingCapacity
        if ($verbose) { print "$ltime rcap $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        print "$ltime Batt $batt remaining capacity $data mAh\n" ;
      } elsif ($cmd eq '10' and $seq == 0x81 and $type eq '01') {
# full charge capacity  unsigned int mAh
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime capacity  $line\n" ; }
        print "$ltime Batt $batt full capacity $data mAh\n" ;
#      } elsif ($cmd eq '11' and $seq == 0x81 and $type eq '01') {
# RunTimeToEmpty - field from Smart Battery spec. does not seem valid
#        $data = hex($data[5].$data[4]) ;
#        if ($verbose) { print "$ltime runtime  $line\n" ; }
#        print "$ltime Batt $batt run time $data min\n" ;
#      } elsif ($cmd eq '12' and $seq == 0x81 and $type eq '01') {
# AvRunTimeToEmpty - field from Smart Battery spec. does not seem valid
#        $data = hex($data[5].$data[4]) ;
#        if ($verbose) { print "$ltime avruntime  $line\n" ; }
# field from Smart Battery spec. does not seem valid
#        print "$ltime Batt $batt average run time $data min\n" ;
      } elsif ($cmd eq '14' and $seq == 0x81 and $type eq '01') {
# charging current unsigned int mA
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime charge $line\n" ; }
        print "$ltime Batt $batt charging current $data mA\n" ;
      } elsif ($cmd eq '15' and $seq == 0x81 and $type eq '01') {
# charging voltage  unsigned int mV
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime charg volts $line\n" ; }
        print "$ltime Batt $batt charging voltage $data mV\n" ;
      } elsif ($cmd eq '17' and $seq == 0x81 and $type eq '01') {
# cycle count unssigned int
	if ($verbose) { print "$ltime cycle $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        print "$ltime Batt $batt cycle count $data\n" ;
      } elsif ($cmd eq '18' and $seq == 0x81 and $type eq '01') {
# DesignCapacity
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime dcap $line\n" ; }
        print "$ltime Batt $batt design capacity $data mAh\n" ;
      } elsif ($cmd eq '19' and $seq == 0x81 and $type eq '01') {
# DesignVoltage
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime dvolt $line\n" ; }
        print "$ltime Batt $batt design voltage $data mV\n" ;
      } elsif ($cmd eq '1B' and $seq == 0x81 and $type eq '01') {
# manufacture date
        $data = hex($data[5].$data[4]) ;
        my $y = ($data >> 9) + 1980 ;
        my $m = ($data >> 5) & 0xf ;
        my $d = $data & 0x1f ;
        if ($verbose) { print "$ltime date $line\n" ; }
        print "$ltime Batt $batt built $y-$m-$d\n" ;
      } elsif ($cmd eq '1C' and $seq == 0x81 and $type eq '01') {
# serial number
        $data = hex($data[5].$data[4]) ;
        if ($verbose) { print "$ltime SN $line\n" ; }
        print "$ltime Batt $batt S/N $data\n" ;
#      } elsif ($cmd eq '1E' and $seq == 0x81 and $type eq '01') {
# remaining capacity  unsigned int mAh - field from Smart Battery spec. does not seem valid
#        $data = hex($data[5].$data[4]) ;
#        if ($verbose) { print "$ltime rcap0 $line\n" ; }
#        print "$ltime Batt $batt remaining capacity 0 $data mAh\n" ;
      } elsif ($cmd eq '24' and $seq == 0x01 and $type eq '02') {
# voltage block unsigned int value/1000 mV cell 1-7
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $v[1] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ; $valid = 1 ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ; $lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '24') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $v[2] = hex($data[3].$d7) ;
        $v[3] = hex($data[5].$data[4]) ;
        $v[4] = hex($data[7].$data[6]) ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ; $lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '24') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        } 
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $v[5] = hex($data[4].$data[3]) ;
        $v[6] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ; $lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '24') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage1-7 $line\n" ; }
        $v[7] = hex($data[3].$d7) ;
        unless ($seq & 0x80) { print "$ltime bad seq $seq\n" ; $valid = 0 ; }
        if ($valid) { print "$ltime Batt $batt voltage1-7 $v[1] $v[2] $v[3] $v[4] $v[5] $v[6] $v[7] mV\n" ; }
      } elsif ($cmd eq '25' and $seq == 0x01 and $type eq '02') {
# voltage block unsigned int value/1000 mV cell 8-14
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $v[8] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ; $valid = 1 ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ; $lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '25') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage8-14 $line\n" ; }
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $v[9] = hex($data[3].$d7) ;
        $v[10] = hex($data[5].$data[4]) ;
        $v[11] = hex($data[7].$data[6]) ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ; $lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '25') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage8-14 $line\n" ; }
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $v[12] = hex($data[4].$data[3]) ;
        $v[13] = hex($data[6].$data[5]) ;
        $d7 = $data[7] ;
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '25') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        if ($verbose) { print "$ltime Batt $batt voltage8-14 $line\n" ; }
        $v[14] = hex($data[3].$d7) ;
        unless ($seq & 0x80) { print "$ltime bad seq $seq\n" ; $valid = 0 ; }
        if ($valid) { print "$ltime Batt $batt voltage8-14 $v[8] $v[9] $v[10] $v[11] $v[12] $v[13] $v[14] mV\n" ; }
      } elsif ($cmd eq '2A' and $seq == 0x01 and $type eq '02') {
# current block signed long 0-65535 mA
        $valid = 1 ; 
	if ($verbose) { print "$ltime Batt $batt current $line\n" ; }
        my $base = 65536 ;
        @data0 = @data ;
        $data =  hex($data[6].$data[7]) ;
        if ($data) { $data = $base - $data ; }
        $data =  hex($data[6].$data[5]) ;
        if ($data) { $data = $base - $data ; }
 	$t0 = $t ; # time of first frame
        while (<STDIN>) {
          chomp ; $lineno++ ;
          &do_line($_)  ; if ($id eq '500' and $cmd eq '2A') { last ; }
	  if (($t - $t0) > $tseek ) {
	    print "$ltime missed second frame in $tseek sec\n" ; 
            $valid = 0 ; last ;
          }
        }
        unless ($seq & 0x80) { 
          print "$ltime bad seq $seq\n" ; $valid = 0 ; 
        }
        if ($verbose) { print "$ltime Batt $batt current $line\n" ; }
        unless (defined($data[7])) {
          print "Error - some data undefined\n" ;
          next ;
        }
        $data = unpack("l>", pack("H8",$data[3].$data0[7].$data0[6].$data0[5])); # convert as 32-bit signed value
        if ($valid) { print "$ltime Batt $batt Current $data mA\n" ; }
        $current{$batt} = $data ; $tcurrent = 0 ;
        my $n = 0 ; foreach $batti (keys %current) {
          $tcurrent += $current{$batti} ;
        }
        $tcurrent /= 1000 ; # compute total current from all batteries
        print "$ltime Total current $tcurrent A\n" ;
      } elsif ($cmd eq '3E' and $seq == 0x81 and $type eq '01') {
# voltage unsigned int value/1000 mV cell 15
	if ($verbose) { print "$ltime cell 15 $line\n" ; }
        $v[15] = hex($data[5].$data[4]) ;
        print "$ltime Batt $batt cell 15 voltage $v[15] mV\n" ;
      } elsif ($cmd eq '3F' and $seq == 0x81 and $type eq '01') {
# voltage unsigned int value/1000 mV cell 16
	if ($verbose) { print "$ltime cell 16 $line\n" ; }
        $v[16] = hex($data[5].$data[4]) ;
        print "$ltime Batt $batt cell 16 voltage $v[16] mV\n" ;
        my $vmin = 10000 ; my $vmax = 0 ; my $vavg = 0 ; 
        my $vdef = 1 ; 
# compute range of cell voltages in one battery; voltages should roughly match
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
          my $vrange = sprintf("%.1f",($vmax-$vmin)/2) ; 
          print "$ltime Cell average volts $vavg +\- $vrange V\n" ;
        }
      } elsif ($type eq '0B') {
        print "$ltime Communication failure $line\n" ;
      } elsif ($type eq '0C') {
        print "$ltime Checksum error $line\n" ;
      } elsif ($seq == 0x81 and $type eq '01') {
        if ($verbose) { print "$ltime cmd $line\n" ; }
        $data = hex($data[5].$data[4]) ;
        print "$ltime CMD $cmd data $data\n" ;
      }
    }
}
sub do_line {
  local $_ = shift ;
  s/[\s]+Length.*// ;
  if (/can0/) {
#    print "$_\n" ;
    if (/\(([\d\.]+)\)(.*)/) {
      $t = $1 ; $line = $2 ; my $ds = $t - int($t) ;
      my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime($t);
      $ltime = sprintf ("%4.4d-%2.2d-%2.2d_%2.2d:%2.2d:%07.4f",$year+1900,$mon+1,$mday,$hour,$min,$sec+$ds) ;
    } else {
      $line = $_ ; $t = 0 ;
    }
    $line =~ tr/ / /s ;
    my @F = split(' ',$line) ;
    $id = $F[1] ; my $dlc =  $F[2] ; @data = @F[3..@F-1] ;
    if ($F[4]) { 
      $cmd = $data[0] ; $seq = hex($data[1]) ; $type = $data[2] ; $src = $data[3] ;
    }
# D0 command ID, D1 sequence, D2 command type, D3 source address, D4-n data
  }
}
