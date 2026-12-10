# Tsumikara’s Guild Craftbook

Eigenständige Ausgabe für World of Warcraft: Forever 1.60.1 (Interface 16001). Rahmen, Verzierungen und Schaltflächen werden direkt im Lua-Code gezeichnet. Schrift und Spielsymbole lädt das Add-on aus dem installierten WoW-Client.

Den Ordner `TsumikarasGuildCraftbook` nach `World of Warcraft\_forever_\Interface\AddOns\` kopieren und WoW neu starten. Das Fenster öffnet sich mit `/tgc` oder über das Add-on-Menü. Eine Taste lässt sich in den Add-on-Einstellungen zuweisen. Wähle in TGC einen gelernten Beruf und warte, bis seine aktuellen Rezeptdaten angezeigt werden.

### Upgrade von Version 1.5.9 oder älter

Der technische Add-on-Ordner heißt ab Version 1.5.10 `TsumikarasGuildCraftbook`. Schließe WoW vor dem Update und sichere den Ordner `_forever_/WTF`. Kopiere in den dortigen `SavedVariables`-Ordnern jede Datei namens `BerufskompassForever.lua` im selben Verzeichnis nach `TsumikarasGuildCraftbook.lua`, sofern die neue Datei noch nicht vorhanden ist. So übernimmt WoW deine gespeicherten Add-on-Daten. Stelle vor dem Spielstart sicher, dass in `Interface/AddOns` nur die neue Kopie aktiv ist.

## Funktionen

- Im eigenständigen Reiter **Raids** findest du rollenbezogene Verbrauchsgüter für Tiefengrabhügel, Hyjalgipfel und Onyxias Hort. Die Liste zeigt Beruf, benötigte Charakterstufe und bekannte Gildenhersteller.
- Die Rezeptfreigabe lässt sich direkt im Reiter **Gilde** ein- und ausschalten.

- Unter **Planer → Materialliste** kannst du benannte Projekte anlegen und Rezepte in der gewählten Menge hinzufügen. Die Liste bleibt beim Schließen des Handwerksbuchs geöffnet.
- Projekte und erfasste Bestände sind charakterübergreifend verfügbar. Die Materialsymbole zeigen den zuletzt bekannten Bestand pro Charakter. Taschen werden beim Einloggen erfasst, die Bank beim Öffnen. Bekannte Materialhändler lassen sich über die Symbole auf der Karte anzeigen.
- Herstellungsanfragen sind in **Eigene Anfragen** und **Gildenanfragen** aufgeteilt. Gelernte Berufe zeigen den aktuellen Skill direkt auf der Berufsschaltfläche.

- Unter **Planer** findest du den Levelplaner mit gespeichertem Skillziel und den Profitplaner. Beide zeigen gespeicherte Auktionspreise. Der Profitplaner schätzt den Gewinn vor Gebühren und die Zukaufkosten für fehlende Materialien.
- Auktionspreise werden bei geöffnetem Auktionshaus erfasst und bleiben danach im Handwerksbuch verfügbar. Die Schätzung verwendet zuletzt erfasste Angebote.
- Im Gildenreiter werden geteilte Rezeptlisten automatisch abgefragt. Unter **Gesuchte Rezepte** siehst du die Vormerkungen deiner Gilde. In den Einstellungen kannst du die Freigabe deiner eigenen Rezeptliste aktivieren.
- Mit **Bei Gilde anfragen** erstellst du einen Herstellungsauftrag. Gildenmitglieder können ihn übernehmen. Der Status kann anhand bestätigter WoW-Post und entnommener Anhänge automatisch aktualisiert werden. Für den Postabgleich brauchen beide Spieler die aktuelle Version.
- Bei Verzauberungen zeigt der Tooltip am ausgewählten Gegenstand seine aktuellen Werte. Das Tutorial erklärt die neuen Funktionen auf Deutsch und Englisch.

## Rezeptdaten

Unter **Cooldowns** stehen die erfassten Handwerks-Cooldowns des aktuellen Charakters und ihre Ablaufzeit. Öffne einen gelernten Beruf in Tsumikara’s Guild Craftbook, um bereits laufende Cooldowns zu erfassen. Beim Ablauf erscheint eine lokale Chatmeldung mit dem Rezeptnamen. Wenn WoW geschlossen ist, erscheint die Meldung beim nächsten Login mit diesem Charakter. Der Ton verwendet die eingebaute Peon-Sprachzeile und lässt sich in den Add-on-Einstellungen anhören oder abschalten.

Beim eigenen Loot einer zuordenbaren Vorlage erscheint eine lokale Chatmeldung, wenn sie laut zuletzt geteiltem Stand einem Gildenmitglied fehlt. Im Gildenreiter prüft **Taschen und Bank prüfen** bereits vorhandene Vorlagen und zeigt die jeweiligen Mengen sowie den Gildenbedarf mit Datum des Rezeptstands. Die persönliche Bank wird beim Öffnen erfasst und bei Änderungen aktualisiert. Bei geschlossener Bank zeigt der Abgleich den letzten gespeicherten Stand mit Zeitstempel.

Der Rezeptkatalog speichert Funde beim Looten und beim Prüfen von Taschen und Bank. Liefert der Client für die Vorlage einen eindeutigen Gegner als Beutequelle, erscheint dessen Name oder NPC-ID in der Herkunft. Weitere beobachtete Gegner werden ergänzt. Bei aktivierter Gildenfreigabe werden neue zuordenbare Funde und ihre Quellen an gerade erreichbare Add-on-Nutzer in der eigenen Gilde gesendet. Bestandsmengen und Bankdaten bleiben lokal.

Der Abgleich berücksichtigt andere Gildenmitglieder mit datiertem Rezeptstand für den passenden Beruf. Ein fehlender Eintrag zeigt möglichen Bedarf anhand dieses Stands. Die Anzeige prüft keine Handelbarkeit oder weiteren Lernvoraussetzungen. Die Zuordnung der Vorlagen stammt aus [LibProfessionDB 1.10.1](https://www.curseforge.com/wow/addons/libprofessiondb/files/9653856) (MIT, siehe [MIT-Lizenz von LibProfessionDB](TsumikarasGuildCraftbook/LICENSE-ProfessionDB.txt)) und kann durch eindeutige Rezept-IDs aus dem Spiel ergänzt werden. Als Rezept erkannte Gegenstände ohne Zuordnung werden mit einem Hinweis angezeigt.

- Der Offline-Katalog verwendet [Reagent Skill Tips](https://github.com/megasejfar/ReagentSkillTips/blob/main/Data.lua) mit Forever-Daten aus LibProfessionDB und dem Forever-Client. Die MIT-Hinweise stehen in `Catalog.lua` und der [MIT-Lizenz von Reagent Skill Tips](TsumikarasGuildCraftbook/LICENSE-ReagentSkillTips.txt).
- Händler und Trainerdaten stammen von [Efficient Games](https://efficient.games) unter [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Aus den [Beobachtungen](https://github.com/JIVESCORP/eg-link-output-wowf/tree/main/data/wowf/1.60.1.71139) wurden bestätigte Traineranforderungen und per eindeutigem Rezeptnamen zugeordnete Händler extrahiert.
- Ergänzend enthält `SourceHints.lua` Forever-Händlerbeobachtungen, automatische Lernmethoden und historische Bezugsquellen aus [LibProfessionDB 1.10.1](https://www.curseforge.com/wow/addons/libprofessiondb/files/9653856) (MIT). Historische Quellen sind ausdrücklich als für Forever unbestätigt gekennzeichnet. Fehlt eine Quelle, steht beim Rezept „Bezugsquelle für Forever noch nicht erfasst“.
- Kräuterkunde und Kürschnerei beziehen ihre Rezeptliste beim Öffnen aus dem Forever-Client.

## Urheberrecht

© 2026 Tsumikara. Alle Rechte am eigenen Code von Tsumikara’s Guild Craftbook vorbehalten. Für eingebundene Drittbestandteile gelten die jeweils angegebenen Lizenzen.
