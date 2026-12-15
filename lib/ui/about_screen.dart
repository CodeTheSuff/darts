import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/error_log.dart';
import 'error_log_screen.dart';

import '../data/storage.dart';
import 'logo.dart';
import 'theme.dart';

const appVersion = '3.5.1';

/// Android versionCode (muss zu pubspec.yaml passen) – für den Update-Vergleich mit dem Server.
const appBuild = 26;

/// Neuerungen je Version (neueste zuerst).
const changelog = <String, List<(IconData, String, String)>>{
  '3.5.1': [
    (Icons.phone_iphone_rounded, 'iPhone/iPad: wirklich ganzer Bildschirm', 'Der graue Balken unten in der App vom Home-Bildschirm ist jetzt auf allen Geräten weg'),
  ],
  '3.5.0': [
    (Icons.text_fields_rounded, 'Neues Minispiel DART', 'Überbiete den Wurf deines Vorgängers – wer es nicht schafft, bekommt einen Buchstaben. Wer DART hat, ist raus. Auch mit Bot und online'),
    (Icons.phone_iphone_rounded, 'iPhone: ganzer Bildschirm', 'Als App vom Home-Bildschirm füllt Darts jetzt den ganzen Bildschirm – kein grauer Balken mehr unten'),
  ],
  '3.4.0': [
    (Icons.set_meal_rounded, 'Big Fish', 'Beim 170er-Finish schwimmt ein großer Fisch durchs Bild'),
    (Icons.emoji_events_rounded, 'High-Finish-Animationen', 'Ab 100 Konfetti, ab 130 Scheinwerfer, ab 160 Monster-Finish mit Feuerwerk'),
    (Icons.local_fire_department_rounded, 'Eigene Animation je 10 Punkte', 'Ab 100: Schockwelle, Blitze, Wirbel, Flammen, Feuerwerk, Meteore, Warp, Goldregen'),
    (Icons.filter_alt_rounded, 'Statistik nach Modus filtern', 'X01 (auch je 301/501/701), Training und Minispiele – auch im Direktvergleich'),
  ],
  '3.3.0': [
    (Icons.live_tv_rounded, 'Neues Design „Broadcast“', 'Wie die TV-Einblendung: flache Karten mit Farbbalken, schmale TV-Zahlen, Gelb als Akzent'),
    (Icons.dialpad_rounded, 'Breitere Tasten', 'Der Tastenblock reicht fast bis an den Rand – alle Tasten gleich breit'),
    (Icons.swap_horiz_rounded, 'Host übergeben', 'Im Koppeln-Fenster: ein anderes Gerät führt den Raum weiter – online mit gleichem Code, Spiel und Turnier gehen mit'),
    (Icons.local_laundry_service_rounded, 'Waschmaschine', 'Neue Taste unter der 50 trägt 5, 20 und 1 ein – mit eigener Schleuder-Animation'),
    (Icons.rotate_right_rounded, 'Anwurf immer reihum', 'Auch zu Beginn eines neuen Sets beginnt der Nächste – nie zweimal derselbe'),
    (Icons.speed_rounded, 'Average bei allen', 'Auch Spieler, die gerade nicht dran sind, zeigen ihren Leg-Average'),
  ],
  '3.2.1': [
    (Icons.swipe_rounded, 'iPhone: Wischen beendet kein Spiel', 'Das Spiel verlässt du nur noch über den Pfeil oben links'),
  ],
  '3.2.0': [
    (Icons.sync_rounded, 'Kein Spielstand geht verloren', 'Verbindung weg? Weiterzählen – die Würfe werden nachgetragen, bei zwei Ständen fragt der Host'),
    (Icons.wifi_tethering_rounded, 'Verbinden im Spiel', 'Verbindungssymbol oben antippen: Raum eröffnen, Geräte steigen direkt ein'),
    (Icons.dns_rounded, 'Server voreingestellt', 'darts.holypenguin.net ist eingetragen – ändern unter Einstellungen → Daten'),
    (Icons.view_carousel_rounded, 'Turnier-Anzeige zum Antippen', 'Ansichten wählen oder wischen, Automatik an/aus, neu: Letztes Spiel'),
    (Icons.undo_rounded, 'Letzten Wurf zurück', 'Nach dem Spielende vertippt? Zurück ins Spiel, bevor das Ergebnis gespeichert wird'),
    (Icons.format_list_numbered_rounded, '„Letzte“ mit allen Pfeilen', 'Die letzte Aufnahme steht mit den drei Pfeilen und der Summe da'),
    (Icons.ads_click_rounded, 'Stellen-Vorschlag überall', 'Auch mit 1 Dart und in Checkout-Training, 121 und Catch 40'),
    (Icons.grid_on_rounded, 'Cricket neu sortiert', '15 oben bis 20 und Bull, Runden auch „Offen“ bis einer fertig ist'),
    (Icons.gps_fixed_rounded, 'Killer mit Single oder Triple', 'Bei Single zählt S = 1, D = 2, T = 3 Leben'),
    (Icons.trending_down_rounded, "Bob's 27 mit Minuspunkten", 'Wahlweise spielen alle bis zum Bull'),
    (Icons.all_inclusive_rounded, 'Bis zum Finish', 'Catch 40 und Checkout-Training: werfen, bis gecheckt ist'),
    (Icons.looks_one_rounded, 'Halve It mit Startpunkten', '0, 40 oder 100 Punkte – Standard 40'),
  ],
  '3.1.0': [
    (Icons.link_rounded, 'Mit einem Tipp verbinden', 'Seite /app des Servers: App laden und „App mit diesem Server verbinden“'),
    (Icons.verified_rounded, 'Versionen passen zusammen', 'Ist eine App im Raum zu alt, sagt Darts, wo aktualisiert werden muss'),
    (Icons.crop_square_rounded, 'Logo bis zum Rand', 'Der Frost-Rahmen sitzt jetzt ganz außen – auf Android passend zur Icon-Form'),
  ],
  '3.0.0': [
    (Icons.public_rounded, 'Online spielen', 'Über den Server per 6-stelligem Raum-Code – auch von verschiedenen Orten'),
    (Icons.phone_iphone_rounded, 'Darts im Browser', 'Web-App für iPhone, iPad und jeden Browser – spielt online mit Android zusammen'),
    (Icons.system_update_rounded, 'Updates direkt vom Server', 'Die App meldet neue Versionen und lädt sie selbst herunter'),
    (Icons.ac_unit_rounded, 'Neues Logo', 'Eisblauer Pfeil im Frost-Rahmen'),
    (Icons.sort_rounded, 'Statistik sortiert', 'Wer zuletzt gespielt hat, steht oben'),
  ],
  '2.10.1': [
    (Icons.swap_calls_rounded, 'Checkout-Training abwechselnd', '121, Catch 40 und Checkout-Training: je 3 Darts, dann ist der Nächste dran'),
    (Icons.skip_next_rounded, 'Runde überspringen', 'Ist einer fertig, kann der Rest der Runde nach Rückfrage übersprungen werden'),
    (Icons.tune_rounded, 'Regeln oben', 'Vor dem Spiel stehen die Regeln jetzt über den Spielern'),
    (Icons.volume_off_rounded, 'Ansage „1“ nur in X01', 'Dreimal die 1 wird nur im X01-Match und im Turnier angesagt'),
  ],
  '2.10.0': [
    (Icons.dialpad_rounded, 'Neue Eingabe im Spiel', 'Zahlen in 4 Spalten, rechts Zurück, 0, 25 und 50 – Double/Triple unten, die Tasten zeigen dann D bzw. T'),
    (Icons.flag_rounded, 'Finish-Feld pro Dart', 'Der Finish-Weg steht in einem Bereich je Dart: Double grün, Triple orange, Single weiß'),
    (Icons.speed_rounded, 'Average pro Leg', 'Im Spiel zählt der Average nur das laufende Leg, die Endzusammenfassung weiter das ganze Spiel'),
  ],
  '2.9.2': [
    (Icons.tv_rounded, 'Neuer Wartebildschirm der Anzeige', 'Schwarz mit leuchtendem Logo, bis am Handy ein Spiel oder Turnier startet'),
  ],
  '2.9.1': [
    (Icons.speed_rounded, 'Flüssigeres Scrollen', 'Statistik-Seiten mit Trefferbildern ruckeln nicht mehr'),
  ],
  '2.9.0': [
    (Icons.menu_book_rounded, 'Großes Tutorial', 'Jede Funktion ausführlich erklärt – in den Einstellungen unter „Tutorial“'),
    (Icons.school_rounded, 'Einführung aktualisiert', 'Der kurze Rundgang zeigt am Ende, wo das große Tutorial ist'),
    (Icons.auto_awesome_rounded, 'Neues Logo', 'Leuchtender Pfeil auf Anthrazit – auch größer auf dem Homebildschirm'),
  ],
  '2.8.0': [
    (Icons.adjust_rounded, 'Mehrere Scheiben im Turnier', 'Jedes Handy trägt sein eigenes Turnierspiel ein – die Anzeige zeigt alle oder eine Scheibe'),
    (Icons.blur_circular_rounded, 'Trefferbild nach jedem Leg', 'Für jeden Spieler eine Scheibe – auch nach Training und Minispielen, mit passender Statistik'),
    (Icons.ios_share_rounded, 'Schöneres Teilen-Bild', 'Mit Logo, Statistik und Trefferbild – für einen Spieler oder alle'),
    (Icons.emoji_events_rounded, 'Turnier-Anzeige neu', 'Groß und gut lesbar: Baum/Tabelle, als Nächstes und letzte Ergebnisse im Wechsel'),
    (Icons.sync_rounded, 'Automatisch weiter nach Absturz', 'Raum und Verbindung werden beim Neustart wiederhergestellt (bis 30 Minuten)'),
    (Icons.casino_rounded, 'Ausbullen überall', 'Auch bei Training und Minispielen mit mehreren Spielern'),
    (Icons.radio_button_checked_rounded, 'Cricket: Bull 50', 'Eigene Taste für das Bullseye'),
  ],
  '2.7.0': [
    (Icons.record_voice_over_rounded, 'Eigene Ansagen', '80–180, Bullseye, „1“ und „You win“ mit deinen Sounds – die Computerstimme ist entfernt'),
    (Icons.celebration_rounded, 'Feuerwerk bei 180', 'Großes Feuerwerk, die 180 bleibt 3 Sekunden länger stehen'),
    (Icons.timer_rounded, 'Längere Animationen', 'Alle Jubel-Animationen bleiben eine Sekunde länger'),
    (Icons.auto_awesome_rounded, 'Neues Logo', 'Senkrechter Pfeil zwischen zwei Halbkreisen'),
  ],
  '2.6.0': [
    (Icons.leaderboard_rounded, 'Leg-Statistik', 'Nach jedem Leg: Average, First 9, Checkout, hohe Aufnahmen im Vergleich'),
    (Icons.query_stats_rounded, 'Match-Statistik', 'Am Ende Vergleichstabelle, alle Legs und Trefferbild – dann Fortsetzen'),
    (Icons.tv_rounded, 'Anzeige', 'Statistiken groß auf dem Tablet und ein neuer Wartebildschirm'),
  ],
  '2.5.0': [
    (Icons.build_circle_rounded, 'Stabiler', 'Keine Abstürze im Grafiktreiber mehr, Töne ohne Hänger, Caller wird nicht mehr stummgeschaltet'),
    (Icons.format_list_numbered_rounded, 'Ausbullen mit Reihenfolge', 'Alle Spieler der Reihe nach antippen – 1., 2., 3. …'),
    (Icons.groups_rounded, 'Bis zu 8 Spieler', 'Auch auf der Anzeige als kompakte Kacheln'),
    (Icons.my_location_rounded, 'Stell-Tipp', 'Kein Finish mehr möglich? Die App zeigt, worauf du stellst, z. B. 15 · Rest 32 (D16)'),
    (Icons.emoji_events_rounded, 'Um Plätze weiterspielen', 'Ab 3 Spielern nach dem Sieg um Platz 2, 3 … weiterspielen'),
  ],
  '2.4.3': [
    (Icons.flag_rounded, 'TV-Checkouts', 'Finish-Wege aus der Standard-Checkouttabelle, z. B. 121 = T20 · T11 · D14'),
    (Icons.skip_next_rounded, 'Als Nächstes', 'Die Anzeige zeigt im Turnier die nächste Paarung'),
  ],
  '2.4.2': [
    (Icons.wifi_find_rounded, 'Gerätesuche repariert', 'Sucht in großen WLANs gleichmäßig statt alles auf einmal – findet die anderen Geräte jetzt zuverlässig'),
    (Icons.keyboard_rounded, 'Einfacher verbinden', 'Kurzadresse am Host, der Netzanfang ist beim Eintippen schon ausgefüllt'),
  ],
  '2.4.1': [
    (Icons.key_rounded, 'Kopplung mit Schlüssel', 'Gekoppelte Geräte weisen sich gegenseitig aus – Fremde können sich nicht als dein Gerät ausgeben'),
    (Icons.tv_rounded, 'Mitspielen oder Anzeige', 'Klare Auswahl beim Verbinden und jederzeit umschaltbar'),
    (Icons.auto_awesome_rounded, 'Logo', 'Größere Scheibe in der Ecke'),
    (Icons.build_rounded, 'Verbesserungen', 'Turnier-Abgleich mit Korrekturen, sparsamere Suche, kleinere Fehler behoben'),
  ],
  '2.4.0': [
    (Icons.swap_horiz_rounded, 'Single Out anbieten', 'Wer 5 Aufnahmen am Double hängt, kann das Leg auch single beenden'),
    (Icons.tv_rounded, 'Größere Anzeige', 'Finish-Weg, Darts, Namen und Average auf dem 2. Bildschirm viel größer'),
    (Icons.verified_user_rounded, 'Sichere Kopplung', 'Neue Geräte müssen am Host bestätigt werden, der Code wird nicht mehr verraten'),
    (Icons.speed_rounded, 'Schneller', 'Schnellere Gerätesuche und flüssigeres Spiel mit gekoppelten Geräten'),
    (Icons.bug_report_rounded, 'Fehlerprotokoll', 'Fehler und Hänger werden gespeichert und lassen sich teilen'),
  ],
  '2.3.0': [
    (Icons.devices_rounded, 'Bekannte Geräte', 'Einmal gekoppelt, danach mit einem Tippen wieder verbinden'),
    (Icons.pin_rounded, 'Fester Raum-Code', 'Bleibt immer gleich und ist in den Einstellungen änderbar'),
    (Icons.wifi_find_rounded, 'Suche in großen WLANs', 'Findet Räume jetzt auch in großen Netzen'),
  ],
  '2.2.0': [
    (Icons.tv_rounded, 'Schönere Anzeige', 'Scoreboard mit den 3 Darts der Aufnahme, Jubel-Animationen und hervorgehobenem Sieger'),
    (Icons.wifi_find_rounded, 'Bessere Gerätesuche', 'Findet Räume jetzt auch in WLANs, die Broadcasts blockieren'),
  ],
  '2.1.0': [
    (Icons.tune_rounded, 'Eigene Bots', 'Average und Doppelquote frei einstellen oder einen Bot auf deinem Niveau wählen'),
    (Icons.record_voice_over_rounded, 'Neue Caller-Stimme', 'Tiefe Männerstimme, „180“ wie im TV, Stimme in den Einstellungen wählbar'),
    (Icons.auto_awesome_rounded, 'Neues Logo', 'Helles, blaues App-Icon'),
  ],
  '2.0.0': [
    (Icons.palette_rounded, 'Neues Design', '5 Themes, „Automatisch“ wie das Handy, größere Schrift, Modus für Farbschwäche'),
    (Icons.emoji_events_rounded, 'Turniere', 'K.o., Doppel-K.o., Gruppen und Liga für 3–32 Spieler'),
    (Icons.smart_toy_rounded, 'Bots', 'Spiel gegen Bots von Leicht bis Profi'),
    (Icons.wifi_tethering_rounded, 'Handys koppeln', 'Gemeinsam eintragen, Scoreboard-Anzeige und automatischer Datenabgleich'),
    (Icons.record_voice_over_rounded, 'Caller', 'Ansage der Punkte und Restpunkte wie im TV'),
    (Icons.insights_rounded, 'Mehr Statistik', 'Verlauf, Match-Historie, Direktvergleich, Doppel-Analyse und Erfolge'),
    (Icons.ios_share_rounded, 'Ergebnis teilen', 'Ergebniskarte als Bild für WhatsApp & Co.'),
  ],
};

/// Lizenz der mitgelieferten Schrift registrieren (einmalig).
void registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    try {
      final text = await rootBundle.loadString('assets/fonts/OFL.txt');
      yield LicenseEntryWithLineBreaks(['Barlow (Schrift)'], text);
    } catch (_) {}
  });
}

/// Zeigt „Was ist neu“ einmal nach einem Update – beim allerersten Start nicht.
Future<void> maybeShowWhatsNew(BuildContext context) async {
  final seen = Store.seenVersion;
  Store.seenVersion = appVersion;
  if (seen == appVersion) return;
  // Erster Start überhaupt (keine Spieler, keine Daten): keine Neuerungen zeigen.
  if (seen == null && Store.profiles.isEmpty) return;
  await showWhatsNew(context);
}

Future<void> showWhatsNew(BuildContext context) {
  final items = changelog[appVersion] ?? const [];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                  width: 40, height: 4, decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const DartsLogo(size: 44),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Was ist neu', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    Text('Version $appVersion', style: TextStyle(color: C.muted, fontSize: 13)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (icon, title, text) in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, color: C.accent, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                                Text(text, style: TextStyle(color: C.muted, fontSize: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            PrimaryButton(label: 'Los geht’s', icon: null, onTap: () => Navigator.pop(ctx)),
          ],
        ),
      ),
    ),
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Über die App')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(
            child: Column(
              children: [
                const DartsLogo(size: 104, radius: 28),
                const SizedBox(height: 14),
                const Text('Darts', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                Text('Version $appVersion', style: TextStyle(color: C.muted)),
                const SizedBox(height: 10),
                Text('Punktezähler, Training, Minispiele und Turniere –\nfür einen oder mehrere Spieler und Handys.',
                    textAlign: TextAlign.center, style: TextStyle(color: C.muted2, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          GlowCard(
            padding: EdgeInsets.zero,
            strength: 0.04,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.new_releases_rounded, color: C.accent),
                  title: const Text('Was ist neu', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: Icon(Icons.chevron_right_rounded, color: C.muted),
                  onTap: () => showWhatsNew(context),
                ),
                Divider(height: 1, color: C.surface3, indent: 14, endIndent: 14),
                ValueListenableBuilder<List<LogItem>>(
                  valueListenable: ErrorLog.entries,
                  builder: (_, list, _) => ListTile(
                    leading: Icon(Icons.bug_report_rounded, color: C.accent),
                    title: const Text('Fehlerprotokoll', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(list.isEmpty ? 'Keine Fehler gespeichert' : '${list.length} Einträge – ansehen und teilen',
                        style: TextStyle(color: C.muted)),
                    trailing: Icon(Icons.chevron_right_rounded, color: C.muted),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ErrorLogScreen())),
                  ),
                ),
                Divider(height: 1, color: C.surface3, indent: 14, endIndent: 14),
                ListTile(
                  leading: Icon(Icons.description_rounded, color: C.accent),
                  title: const Text('Lizenzen', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Verwendete Pakete und die Schrift Barlow', style: TextStyle(color: C.muted)),
                  trailing: Icon(Icons.chevron_right_rounded, color: C.muted),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Darts',
                    applicationVersion: appVersion,
                    applicationIcon: const Padding(padding: EdgeInsets.all(12), child: DartsLogo(size: 64)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Alle Daten bleiben auf deinem Handy. Gekoppelte Handys tauschen Daten nur direkt im eigenen WLAN aus.',
              textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12)),
        ],
      ),
    );
  }
}
