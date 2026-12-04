10 ' MOUSE : souris Symbiface II (port &FD10), PicoCPC
20 MODE 1:INK 0,1:INK 1,24:INK 2,20:INK 3,6:BORDER 1
30 v=INP(&FD10):IF v=255 THEN PRINT "Pas de souris en &FD10":END
40 x=320:y=200:b=0:s=1:n=0
50 LOCATE 1,25:PRINT "Gauche: dessin  Droit: effacer  ESPACE: fin";
60 PRINT CHR$(23);CHR$(1);
70 GOSUB 300
80 v=INP(&FD10):IF v=0 THEN IF INKEY(47)=0 THEN 400 ELSE 80
90 GOSUB 300
100 WHILE v<>0
110 d=v AND 63:IF d>31 THEN d=d-64
120 t=v AND 192
130 IF t=64 THEN x=x+d*s
140 IF t=128 THEN y=y+d*s
150 IF t=192 THEN b=v AND 7
160 n=n+1:v=INP(&FD10)
170 WEND
180 x=MAX(0,MIN(639,x)):y=MAX(0,MIN(399,y))
190 IF b AND 1 THEN PLOT x,y,3
200 IF b AND 2 THEN PRINT CHR$(23);CHR$(0);:CLG:PRINT CHR$(23);CHR$(1);:LOCATE 1,25:PRINT "Gauche: dessin  Droit: effacer  ESPACE: fin";
210 GOSUB 300
220 LOCATE 1,1:PRINT USING "X ### Y ### ";x;y;:PRINT "Boutons";b;" Octets";n;"  ";
230 GOTO 80
300 MOVE x-6,y:DRAWR 12,0,2:MOVE x,y-6:DRAWR 0,12,2:RETURN
400 PRINT CHR$(23);CHR$(0);:MODE 2:PRINT "Fin du test souris.":END
