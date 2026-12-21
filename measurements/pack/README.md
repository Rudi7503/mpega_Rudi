# Zwischenversuch – nur MP3-IMDCT

Der Musikvergleich gegen ed86bf8 war bitgleich. Der nachfolgende 30-Pass-Sweep mit audrelease blieb nach dem Zeitlimit des Agenten aktiv und reagierte nicht auf Ctrl-C. Der Test wurde durch einen bestätigten Neustart beendet. Die Ursache ist ungeklärt. Für diesen Sweep liegt kein gültiges Zeitresultat vor. Die Protokolle hier sind unvollständig und gehen nicht in die Freigabewerte ein.

Der [Folgetest](../dual/README.md) prüft MP2 und MP3 gemeinsam. Er verwendet kürzere Aufrufe, eine Begrenzung auf die erwartete Framezahl plus Fehlererkennung und eine Ctrl-C-Prüfung zwischen den Durchläufen. Diese Prüfung kann keinen einzelnen blockierenden Decoderaufruf unterbrechen.
