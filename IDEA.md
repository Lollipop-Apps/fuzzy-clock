# Fuzzy Clock

## Beschreibung

Ich möchte in MacOS in der Menüleiste die Uhrzeit in einem Fuzzy Format aka Text anzeigen. Anstelle von 14:05 wird kurz nach 2 angezeigt. Mit Fuzzy ist gemeint, dass die Uhrzeit nicht genau angezeigt wird, sondern sich nur alle 5 Minuten ändert, +-2,5 Minuten um die angezeigte Zeit.

Die Stunde wird im 12h Format angezeigt. Minuten werden folgendermaßen angezeigt. Im Deutschen werden Uhrzeiten in 2 verschiedenen Arten angezeigt, je nach Region, Ost oder West.

Es muss eine Resourcendatei für jede beliebige Sprache definieren, in der der Text für die Minuten oder eine beliebige Stunde definiert werden kann. Ost ist der Auslieferungszustand; West ist als Preset umschaltbar (Thomas, 06.12.2026).

| Uhrzeit | Ost | West |
-------------------------------

| 08:00 | Acht Uhr | Acht Uhr
| 08:05 | Kurz nach Acht | 5 nach Acht
| 08:10 | 10 nach Acht | Kurz nach Acht
| 08:15 | Viertel Neun | Viertel nach Acht
| 08:20 | 10 vor halb Neun | 10 vor halb Neun
| 08:25 | Kurz vor halb Neun | Kurz vor halb Neun
| 08:30 | Halb Neun | Halb Neun
| 08:35 | Kurz nach halb Neun | Kurz nach halb Neun
| 08:40 | 10 nach halb Neun | 10 nach halb Neun
| 08:45 | Dreiviertel Neun | Viertel vor Neun
| 08:50 | 10 vor Neun | 10 vor Neun
| 08:55 | Kurz vor Neun | Kurz vor Neun
| 09:00 | Neun Uhr | Neun Uhr

Innerhalb der 5 Minuten kann der angezeigte Text die Farbe in einem Farbverlauf angezeigt werden. Es können 2 Farben definiert werden. Farbe 1 für -2,5min und Farbe 2 für +2,5min. Die App muss beim Login gestartert werden können.

Es muss einen Einstellungsdialog geben, in dem die Farben definiert werden können. In den Einstellungen muss das Flag zum Autostart gesetzt werden können. Am besten sollte in den Einstellungen der Text für Minuten definiert werden können. Hinter dem Text sollten 2 Radiobuttons stehen, mit denen die aktuelle Stunde oder nächste Stunde ausgewählt werden können, so wie bei 8:15 Uhr. Aktuelle Stunde ist Viertel nach Acht und nächste Stunde ist Viertel Neun.

Die Anwendung ist in der aktuellen Swift-Version zu entwickeln.
