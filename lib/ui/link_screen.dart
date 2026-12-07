import 'dart:async';

import 'package:darts_protocol/darts_protocol.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data/sound.dart';
import '../data/storage.dart';
import '../net/link.dart';
import '../net/server_config.dart';
import 'link_coordinator.dart';
import 'theme.dart';
import 'update_dialog.dart';

/// Geräte koppeln – online über den Vermittlungs-Server oder direkt im WLAN / Hotspot.
class LinkScreen extends StatefulWidget {
  const LinkScreen({super.key, this.sheet = false});

  /// Als Fenster über dem Spiel (Verbindungs-Symbol): mit Schließen-Knopf, Hinweis aufs laufende Spiel.
  final bool sheet;

  @override
  State<LinkScreen> createState() => _LinkScreenState();
}

class _LinkScreenState extends State<LinkScreen> {
  final _name = TextEditingController(text: Store.deviceName);
  final _room = TextEditingController();
  bool _busy = false;

  /// Gewählter Weg. Im Browser gibt es nur online.
  late LinkMode _mode;

  Link get l => Link.I;

  @override
  void initState() {
    super.initState();
    l.addListener(_onLink);
    _mode = !Link.lanSupported
        ? LinkMode.online
        : l.role != LinkRole.none
            ? l.mode
            // Ohne eingestellten Server zuerst das WLAN anbieten.
            : (ServerConfig.isPlaceholder ? LinkMode.lan : LinkMode.online);
    // Link wie „…/?room=K7M2QX“ (Code teilen) füllt den Code schon aus.
    if (kIsWeb) {
      final r = Uri.base.queryParameters['room'];
      if (r != null) _room.text = RoomCode.pretty(RoomCode.normalize(r));
    }
    if (_mode == LinkMode.lan && l.role == LinkRole.none) l.startDiscovery();
    if (Link.lanSupported) _loadPrefix();
  }

  @override
  void dispose() {
    l.removeListener(_onLink);
    if (l.role != LinkRole.client) l.stopDiscovery();
    _name.dispose();
    _room.dispose();
    super.dispose();
  }

  void _setMode(LinkMode m) {
    if (m == _mode) return;
    setState(() => _mode = m);
    if (l.role != LinkRole.none) return;
    if (m == LinkMode.lan) {
      l.startDiscovery();
    } else {
      l.stopDiscovery();
    }
  }

  // ---------------------------------------------------------------- Online

  Future<void> _hostOnline() async {
    _saveName();
    setState(() => _busy = true);
    try {
      l.stopDiscovery();
      await l.startOnlineHost();
      Haptics.medium();
    } catch (e) {
      _snack('Raum konnte nicht geöffnet werden: $e');
    }
    if (mounted) setState(() => _busy = false);
    unawaited(UpdateUi.checkNow());
  }

  Future<void> _joinOnline(String code, {bool viewer = false, String? hostDevice, String? name}) async {
    final room = RoomCode.normalize(code);
    if (!RoomCode.isValid(room)) {
      _snack('Bitte den Raum-Code mit ${RoomCode.length} Zeichen eingeben (z. B. ${RoomCode.pretty('K7M2QX')}).');
      return;
    }
    _saveName();
    setState(() => _busy = true);
    LinkCoordinator.viewer = viewer;
    final ok = await l.joinOnline(room, name: name, viewer: viewer, hostDevice: hostDevice);
    if (!mounted) return;
    setState(() => _busy = false);
    unawaited(UpdateUi.checkNow());
    if (!ok) {
      LinkCoordinator.viewer = false;
      _snack(l.status.isEmpty ? 'Keine Verbindung zum Raum' : l.status);
      return;
    }
    Haptics.medium();
    if (viewer) {
      LinkCoordinator.startViewer();
      return;
    }
    _snack(name == null ? 'Im Raum ${RoomCode.pretty(room)}' : 'Verbunden mit $name');
  }

  Future<void> _joinKnownOnline(KnownHost h, {required bool viewer}) =>
      _joinOnline(h.room!, viewer: viewer, hostDevice: h.key != null ? h.device : null, name: h.name);

  Future<void> _shareCode() async {
    final c = l.code;
    if (c == null) return;
    final link = ServerConfig.isPlaceholder ? null : '${ServerConfig.url}/?room=$c';
    final text = 'Spiel mit mir Darts! Raum-Code: ${RoomCode.pretty(c)}\n'
        'In der App: Koppeln → Online → Code eingeben.'
        '${link == null ? '' : '\nIm Browser: $link'}';
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Darts-Raum ${RoomCode.pretty(c)}'));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      _snack('Text kopiert');
    }
  }

  void _onLink() {
    if (!mounted) return;
    setState(() {
      if (l.role != LinkRole.none) _mode = l.mode;
    });
  }

  void _snack(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  void _saveName() {
    final v = _name.text.trim();
    if (v.isNotEmpty) Store.deviceName = v;
  }

  Future<void> _host() async {
    _saveName();
    setState(() => _busy = true);
    try {
      l.stopDiscovery();
      await l.startHost();
      Haptics.medium();
    } catch (e) {
      _snack('Raum konnte nicht geöffnet werden: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _join(String address, int port, String code, String? name,
      {bool viewer = false, String? hostDevice}) async {
    _saveName();
    setState(() => _busy = true);
    LinkCoordinator.viewer = viewer;
    final ok = await l.join(address, port, code, name: name, viewer: viewer, hostDevice: hostDevice);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Haptics.medium();
      l.stopDiscovery();
      if (viewer) {
        LinkCoordinator.startViewer();
        return;
      }
      _snack('Verbunden mit ${name ?? address}');
    } else {
      _snack('Keine Verbindung – Code falsch oder Gerät nicht erreichbar (beide im selben WLAN?)');
      l.startDiscovery();
    }
  }

  /// Fragt den Raum-Code (er wird aus Sicherheitsgründen nicht mehr übers Netz verraten).
  Future<String?> _askCode(String name) async {
    final ctl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Code für „$name“'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Der Code steht auf dem anderen Gerät unter „Raum eröffnen“. Du musst ihn nur einmal eingeben.',
                style: TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 10),
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              onSubmitted: (t) => Navigator.pop(c, t.trim()),
              style: const TextStyle(fontFamily: numFont, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 8),
              decoration: const InputDecoration(labelText: 'Raum-Code', counterText: ''),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Beitreten')),
        ],
      ),
    );
    return v == null || v.isEmpty ? null : v;
  }

  Future<void> _joinRoom(Room r, {bool viewer = false}) async {
    final known = Store.knownHosts.where((h) => h.device == r.device).firstOrNull;
    if (known?.key != null) {
      // schon gekoppelt: per Schlüssel, ohne Code
      await _join(r.address, r.port, '', r.name, viewer: viewer, hostDevice: r.device);
      return;
    }
    final code = r.code ?? await _askCode(r.name);
    if (code == null) return;
    await _join(r.address, r.port, code, r.name, viewer: viewer);
  }

  /// Bekanntes Gerät: erst die aktuell gefundene Adresse, dann die gespeicherte probieren.
  Future<void> _joinKnown(KnownHost h, {required bool viewer}) async {
    final found = l.rooms.value.where((r) => r.device == h.device).firstOrNull;
    final tries = <(String, int, String)>[
      if (found != null) (found.address, found.port, found.code ?? h.code),
      if (found == null || found.address != h.address) (h.address, h.port, h.code),
    ];
    _saveName();
    setState(() => _busy = true);
    LinkCoordinator.viewer = viewer;
    var ok = false;
    for (final (a, p, c) in tries) {
      ok = await l.join(a, p, c, name: h.name, viewer: viewer, hostDevice: h.key != null ? h.device : null);
      if (ok) break;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Haptics.medium();
      l.stopDiscovery();
      if (viewer) {
        LinkCoordinator.startViewer();
        return;
      }
      _snack('Verbunden mit ${h.name}');
    } else {
      _snack('${h.name} ist nicht erreichbar – ist dort der Raum offen und beide im selben WLAN?');
      l.startDiscovery();
    }
  }

  /// Zwei klare Knöpfe: mitspielen (eintragen) oder nur anzeigen (Punktetafel).
  Widget _roleButtons({required VoidCallback onPlay, required VoidCallback onView, bool viewerFirst = false}) => Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : onPlay,
              icon: const Icon(Icons.sports_esports_rounded, size: 18),
              label: const Text('Mitspielen'),
              style: FilledButton.styleFrom(
                backgroundColor: viewerFirst ? C.surface3 : C.dbl,
                foregroundColor: viewerFirst ? C.text : C.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy ? null : onView,
              icon: const Icon(Icons.tv_rounded, size: 18),
              label: const Text('Nur anzeigen'),
              style: FilledButton.styleFrom(
                backgroundColor: viewerFirst ? C.accent : C.surface3,
                foregroundColor: viewerFirst ? C.onAccent : C.text,
              ),
            ),
          ),
        ],
      );

  Future<void> _forget(KnownHost h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${h.name} vergessen?'),
        content: const Text('Das Gerät verschwindet aus „Bekannte Geräte“. Du kannst es jederzeit neu koppeln.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Vergessen')),
        ],
      ),
    );
    if (ok == true) setState(() => Store.forgetHost(h.device));
  }

  Widget _knownTile(KnownHost h, List<Room> rooms) {
    final near = rooms.any((r) => r.device == h.device);
    final col = near ? C.dbl : C.muted;
    return GlowCard(
      tint: near ? C.dbl : null,
      strength: near ? 0.12 : 0.05,
      borderAlpha: near ? 0.45 : 0.2,
      onTap: _busy ? null : () => _joinKnown(h, viewer: h.viewer),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(h.viewer ? Icons.tv_rounded : Icons.phone_android_rounded, color: col, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(h.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(
                      near ? 'In der Nähe · Raum ${h.code}' : 'Zuletzt ${h.address} · Raum ${h.code}',
                      style: TextStyle(color: near ? C.dbl : C.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '${h.name} vergessen',
                onPressed: () => _forget(h),
                icon: Icon(Icons.delete_outline_rounded, color: C.muted2),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _roleButtons(
            onPlay: () => _joinKnown(h, viewer: false),
            onView: () => _joinKnown(h, viewer: true),
            viewerFirst: h.viewer,
          ),
        ],
      ),
    );
  }

  /// Fester Netzanfang dieses Geräts (für Kurzadressen).
  String _prefix = '';

  Future<void> _loadPrefix() async {
    final nets = await Link.networks();
    if (nets.isNotEmpty && mounted) setState(() => _prefix = Link.networkPrefix(nets.first.$1, nets.first.$2));
  }

  Future<void> _manual() async {
    if (_prefix.isEmpty) await _loadPrefix();
    if (!mounted) return;
    final addr = TextEditingController(text: _prefix);
    final code = TextEditingController();
    var viewer = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Raum manuell beitreten'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: addr,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Adresse',
                hintText: _prefix.isEmpty ? 'z. B. 192.168.0.23' : '${_prefix}63.187',
                helperText: _prefix.isEmpty ? null : 'Der Anfang „$_prefix“ ist schon eingetragen – nur den Rest tippen',
              ),
            ),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'Raum-Code', counterText: ''),
            ),
            StatefulBuilder(
              builder: (_, set) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: viewer,
                onChanged: (v) => set(() => viewer = v ?? false),
                title: const Text('Nur anzeigen (Scoreboard)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Beitreten')),
        ],
      ),
    );
    if (ok != true) return;
    final a = Link.completeAddress(addr.text, _prefix);
    var host = a;
    var port = Link.defaultPort;
    if (a.contains(':')) {
      host = a.split(':').first;
      port = int.tryParse(a.split(':').last) ?? port;
    }
    await _join(host, port, code.text.trim(), null, viewer: viewer);
  }

  Future<void> _leave() async {
    await l.leave();
    if (_mode == LinkMode.lan) l.startDiscovery();
  }

  // ---------------------------------------------------------------- Online: nicht gekoppelt

  Widget _onlineIdleView() {
    final known = Store.knownHosts.where((h) => h.online).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ServerConfig.isPlaceholder)
          GlowCard(
            tint: C.danger,
            strength: 0.10,
            borderAlpha: 0.4,
            child: Row(
              children: [
                Icon(Icons.dns_rounded, color: C.danger),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Noch kein Server eingestellt – unter Einstellungen → Daten → Server die Adresse eintragen.'),
                ),
              ],
            ),
          ),
        GlowCard(
          strength: 0.14,
          borderAlpha: 0.5,
          onTap: _busy ? null : _hostOnline,
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: C.accentGradient),
                child: Icon(Icons.public_rounded, color: C.onAccent, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Online-Raum eröffnen', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    Text('Dieses Gerät wird der Host – die anderen geben den Code ein',
                        style: TextStyle(color: C.muted, fontSize: 13)),
                  ],
                ),
              ),
              if (_busy) const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
        ),
        const SectionTitle('Raum beitreten'),
        GlowCard(
          strength: 0.08,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _room,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                maxLength: RoomCode.length + 2,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 \-]')),
                  TextInputFormatter.withFunction(
                      (o, n) => n.copyWith(text: n.text.toUpperCase(), selection: n.selection)),
                ],
                onSubmitted: (t) => _joinOnline(t),
                style: const TextStyle(fontFamily: numFont, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 6),
                decoration: InputDecoration(
                  labelText: 'Raum-Code',
                  hintText: RoomCode.pretty('K7M2QX'),
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              _roleButtons(
                onPlay: () => _joinOnline(_room.text),
                onView: () => _joinOnline(_room.text, viewer: true),
              ),
            ],
          ),
        ),
        if (known.isNotEmpty) ...[
          const SectionTitle('Bekannte Räume'),
          for (final h in known) ...[_knownOnlineTile(h), const SizedBox(height: 8)],
        ],
      ],
    );
  }

  Widget _knownOnlineTile(KnownHost h) => GlowCard(
        strength: 0.06,
        borderAlpha: 0.2,
        onTap: _busy ? null : () => _joinKnownOnline(h, viewer: h.viewer),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(h.viewer ? Icons.tv_rounded : Icons.public_rounded, color: C.accent, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(h.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      Text(
                        'Online-Raum ${RoomCode.pretty(h.room!)}${h.key != null ? ' · ohne erneute Freigabe' : ''}',
                        style: TextStyle(color: C.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '${h.name} vergessen',
                  onPressed: () => _forget(h),
                  icon: Icon(Icons.delete_outline_rounded, color: C.muted2),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _roleButtons(
              onPlay: () => _joinKnownOnline(h, viewer: false),
              onView: () => _joinKnownOnline(h, viewer: true),
              viewerFirst: h.viewer,
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sheet ? 'Geräte verbinden' : (Link.lanSupported ? 'Handys koppeln' : 'Geräte koppeln')),
        automaticallyImplyLeading: !widget.sheet,
        actions: [
          if (widget.sheet)
            IconButton(
              tooltip: 'Schließen',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (Link.lanSupported)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SegmentedButton<LinkMode>(
                segments: const [
                  ButtonSegment(value: LinkMode.online, icon: Icon(Icons.public_rounded), label: Text('Online')),
                  ButtonSegment(value: LinkMode.lan, icon: Icon(Icons.wifi_rounded), label: Text('Im WLAN')),
                ],
                selected: {_mode},
                // Während einer Kopplung nicht umschalten (erst trennen).
                onSelectionChanged: l.role == LinkRole.none ? (s) => _setMode(s.first) : null,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              _mode == LinkMode.online
                  ? 'Gekoppelte Geräte zeigen dasselbe Spiel, und auf jedem kann eingetragen werden. '
                      'Online geht das über das Internet – auch von verschiedenen Orten und mit iPhones im Browser.'
                  : 'Gekoppelte Handys zeigen dasselbe Spiel, und auf jedem kann eingetragen werden. '
                      'Alle Handys müssen im selben WLAN sein – oder eins macht einen Hotspot.',
              style: TextStyle(color: C.muted, fontSize: 13),
            ),
          ),
          GlowCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            strength: 0.04,
            child: TextField(
              controller: _name,
              maxLength: 20,
              onSubmitted: (_) => _saveName(),
              onEditingComplete: _saveName,
              style: const TextStyle(fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                labelText: Link.lanSupported ? 'Name dieses Handys' : 'Name dieses Geräts',
                counterText: '',
                border: InputBorder.none,
                labelStyle: TextStyle(color: C.muted),
              ),
            ),
          ),
          const SizedBox(height: 6),
          switch (l.role) {
            LinkRole.host => _hostView(),
            LinkRole.client => _clientView(),
            LinkRole.none => _mode == LinkMode.online ? _onlineIdleView() : _idleView(),
          },
        ],
      ),
    );
  }

  Widget _idleView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GlowCard(
        strength: 0.14,
        borderAlpha: 0.5,
        onTap: _busy ? null : _host,
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: C.accentGradient),
              child: Icon(Icons.wifi_tethering_rounded, color: C.onAccent, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Raum eröffnen', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  Text('Dieses Handy wird der Host', style: TextStyle(color: C.muted, fontSize: 13)),
                ],
              ),
            ),
            if (_busy) const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
      ),
      const SizedBox(height: 8),
      ValueListenableBuilder<List<Room>>(
        valueListenable: l.rooms,
        builder: (_, all, _) {
          final known = Store.knownHosts.where((h) => h.lan).toList();
          if (known.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Bekannte Geräte'),
              for (final h in known) ...[_knownTile(h, all), const SizedBox(height: 8)],
            ],
          );
        },
      ),
      ValueListenableBuilder<(int, int)>(
            valueListenable: l.scanProgress,
            builder: (_, p, _) => SectionTitle('Räume in der Nähe',
                trailing: p.$2 == 0 || p.$1 >= p.$2 ? 'suche …' : 'durchsucht ${p.$1} / ${p.$2}'),
          ),
      ValueListenableBuilder<List<Room>>(
        valueListenable: l.rooms,
        builder: (_, all, _) {
          final knownIds = {for (final h in Store.knownHosts) if (h.lan) h.device};
          final rooms = all.where((r) => !knownIds.contains(r.device)).toList();
          return Column(
            children: [
              if (rooms.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: C.muted)),
                      const SizedBox(width: 10),
                      Text(
                        all.isEmpty ? 'Noch kein Raum gefunden' : 'Keine weiteren Räume',
                        style: TextStyle(color: C.muted),
                      ),
                    ],
                  ),
                ),
              for (final r in rooms) ...[
                GlowCard(
                  tint: C.dbl,
                  strength: 0.10,
                  borderAlpha: 0.4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.phone_android_rounded, color: C.dbl, size: 30),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                Text(r.address, style: TextStyle(color: C.muted, fontSize: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _roleButtons(
                        onPlay: () => _joinRoom(r),
                        onView: () => _joinRoom(r, viewer: true),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
      TextButton.icon(
        onPressed: _busy ? null : _manual,
        icon: const Icon(Icons.keyboard_rounded),
        label: const Text('Adresse und Code eingeben', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    ],
  );

  /// Online-Host: großer Code zum Ansagen + Teilen.
  Widget _onlineCodeCard() {
    final c = l.code;
    final ok = l.isConnected;
    return GlowCard(
      tint: ok ? C.dbl : C.danger,
      strength: 0.14,
      borderAlpha: 0.5,
      child: Column(
        children: [
          Text(
            'ONLINE-RAUM',
            style: TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              c == null ? '··· ···' : RoomCode.pretty(c),
              style: const TextStyle(
                fontFamily: numFont,
                fontSize: 56,
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
                height: 1.15,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(ok ? Icons.cloud_done_rounded : Icons.cloud_sync_rounded, size: 16, color: ok ? C.dbl : C.danger),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  ok ? 'Raum offen – den Code am anderen Gerät eingeben' : l.status,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ok ? C.muted : C.danger, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: c == null ? null : _shareCode,
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Code teilen', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 4),
          Text(
            'Der Code bleibt gleich, solange der Raum benutzt wird (ohne Nutzung verfällt er nach 24 Stunden).',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.muted2, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _hostView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (l.isOnline) _onlineCodeCard() else GlowCard(
        tint: C.dbl,
        strength: 0.14,
        borderAlpha: 0.5,
        child: Column(
          children: [
            Text(
              'RAUM-CODE',
              style: TextStyle(color: C.muted, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.4),
            ),
            Text(
              l.code ?? '----',
              style: const TextStyle(
                fontFamily: numFont,
                fontSize: 64,
                fontWeight: FontWeight.w800,
                letterSpacing: 8,
                height: 1.1,
              ),
            ),
            Text(
              l.addresses.isEmpty
                  ? 'Keine Netzwerkadresse – WLAN oder Hotspot an?'
                  : 'Adresse: ${l.addresses.map((a) => l.port == Link.defaultPort ? a : '$a:${l.port}').join('  ·  ')}',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontSize: 13),
            ),
            if (_prefix.isNotEmpty && l.addresses.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Am anderen Gerät reicht:', style: TextStyle(color: C.muted, fontSize: 12)),
              Text(
                Link.shortAddress(l.addresses.first, _prefix),
                style: const TextStyle(fontFamily: numFont, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 2),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              'Der Code bleibt immer gleich (änderbar unter Einstellungen → Daten).',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted2, fontSize: 12),
            ),
          ],
        ),
      ),
      SectionTitle('Verbunden', trailing: l.peerCount == 0 ? '1 Gerät' : '${l.peerCount + 1} Geräte'),
      _deviceTile('${Store.deviceName} (${Link.lanSupported ? 'dieses Handy' : 'dieses Gerät'}, Host)', host: true),
      for (final p in l.peers) _deviceTile(p.viewer ? '${p.name} · Anzeige' : p.name, peer: p),
      if (l.peers.any((p) => !p.viewer))
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          child: Text(
            'Mit „Host übergeben“ führt ein anderes Gerät den Raum weiter (z. B. wenn hier der Akku leer wird). '
            'Laufendes Spiel und Turnier gehen mit, alle Geräte verbinden sich von selbst neu.',
            style: TextStyle(color: C.muted2, fontSize: 12),
          ),
        ),
      if (l.peerCount == 0)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            l.isOnline
                ? 'Auf dem anderen Gerät: „Koppeln“ → „Online“ öffnen und den Code eingeben.'
                : 'Auf dem anderen Handy: „Handys koppeln“ öffnen und den Raum antippen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.muted),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        widget.sheet
            ? 'Das laufende Spiel erscheint auf den verbundenen Geräten automatisch.'
            : 'Starte jetzt einfach ein Spiel oder öffne ein Turnier – die anderen Handys zeigen es automatisch.',
        textAlign: TextAlign.center,
        style: TextStyle(color: C.muted2, fontSize: 13),
      ),
      const SizedBox(height: 12),
      _syncCard(),
      const SizedBox(height: 12),
      _trustedCard(),
      const SizedBox(height: 12),
      _leaveButton('Raum schließen'),
    ],
  );

  Widget _clientView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GlowCard(
        tint: l.isConnected ? C.dbl : C.danger,
        strength: 0.14,
        borderAlpha: 0.5,
        child: Row(
          children: [
            Icon(
              l.isConnected
                  ? Icons.link_rounded
                  : (l.isOnline && l.relayStatus == RelayStatus.hostOffline
                      ? Icons.cloud_off_rounded
                      : Icons.link_off_rounded),
              color: l.isConnected ? C.dbl : C.danger,
              size: 34,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.isConnected ? 'Verbunden mit ${l.hostName ?? l.hostAddress ?? 'Host'}' : l.status,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${l.isOnline ? 'Online-Raum ${RoomCode.pretty(l.code ?? '')}' : 'Raum ${l.code}'} · '
                    '${l.isConnected ? '${l.peerCount + 1} Geräte' : 'warte …'}',
                    style: TextStyle(color: C.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (l.isConnected) ...[
        const SizedBox(height: 10),
        GlowCard(
          strength: 0.08,
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
          child: Row(
            children: [
              Icon(LinkCoordinator.viewer ? Icons.tv_rounded : Icons.sports_esports_rounded, color: C.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Nur anzeigen (Punktetafel)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    Text(
                        LinkCoordinator.viewer
                            ? 'Dieses Gerät zeigt nur den Spielstand, eintragen geht hier nicht.'
                            : 'Aus: Auf diesem Gerät kann auch eingetragen werden.',
                        style: TextStyle(color: C.muted, fontSize: 13)),
                  ],
                ),
              ),
              Switch(
                value: LinkCoordinator.viewer,
                onChanged: (v) => setState(() => LinkCoordinator.setViewer(v)),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        'Spiele, die auf einem gekoppelten Handy starten, erscheinen hier automatisch.',
        textAlign: TextAlign.center,
        style: TextStyle(color: C.muted2, fontSize: 13),
      ),
      const SizedBox(height: 12),
      if (l.isConnected) ...[_syncCard(), const SizedBox(height: 12)],
      _leaveButton('Trennen'),
    ],
  );

  /// Geräte, die ohne Nachfrage beitreten dürfen.
  Widget _trustedCard() {
    final trusted = Store.trustedGuests;
    return GlowCard(
      strength: 0.06,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_rounded, color: C.dbl),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Erlaubte Geräte', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            trusted.isEmpty
                ? 'Neue Geräte müssen beim ersten Beitritt hier bestätigt werden.'
                : 'Diese Geräte dürfen ohne Nachfrage beitreten. Neue Geräte musst du bestätigen.',
            style: TextStyle(color: C.muted, fontSize: 13),
          ),
          for (final e in trusted.entries)
            Row(
              children: [
                const SizedBox(width: 4),
                Icon(Icons.devices_rounded, size: 18, color: C.muted2),
                const SizedBox(width: 8),
                Expanded(child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700))),
                IconButton(
                  tooltip: '${e.value} nicht mehr erlauben',
                  icon: Icon(Icons.remove_circle_outline_rounded, color: C.danger),
                  onPressed: () => setState(() => Store.untrustGuest(e.key)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _syncCard() {
    final enabled = l.isConnected && l.peerCount > 0;
    return GlowCard(
      strength: 0.08,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.sync_rounded, color: C.accent),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Spielerdaten abgleichen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ValueListenableBuilder<String?>(
            valueListenable: LinkCoordinator.lastSync,
            builder: (_, v, _) => Text(
              v ??
                  (Store.autoSync
                      ? 'Läuft automatisch beim Koppeln und nach jedem Spiel.'
                      : 'Automatischer Abgleich ist aus (Einstellungen → Daten).'),
              style: TextStyle(color: C.muted, fontSize: 13),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: Key3(
              semantics: 'Jetzt abgleichen',
              enabled: enabled,
              onTap: enabled ? LinkCoordinator.syncNow : null,
              gradient: C.accentGradient,
              borderColor: Colors.transparent,
              radius: 14,
              child: Text(
                'Jetzt abgleichen',
                style: TextStyle(color: C.onAccent, fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _deviceTile(String name, {bool host = false, LinkPeer? peer}) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: EdgeInsets.fromLTRB(12, peer != null && !peer.viewer ? 4 : 12, 4, peer != null && !peer.viewer ? 4 : 12),
    decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        Icon(host ? Icons.router_rounded : Icons.phone_android_rounded, color: host ? C.accent : C.dbl),
        const SizedBox(width: 10),
        Expanded(
          child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        if (peer != null && !peer.viewer)
          TextButton.icon(
            onPressed: _handingOver ? null : () => _handOver(peer),
            icon: const Icon(Icons.swap_horiz_rounded, size: 20),
            label: const Text('Host übergeben'),
          ),
      ],
    ),
  );

  bool _handingOver = false;

  /// Host-Rolle an ein verbundenes Gerät abgeben (mit Rückfrage).
  Future<void> _handOver(LinkPeer p) async {
    if (!p.canHost) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Host übergeben'),
          content: Text('„${p.name}“ hat eine ältere App. Für die Übergabe brauchen alle Geräte '
              'mindestens Version 3.3.0 – bitte dort zuerst aktualisieren.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.swap_horiz_rounded, size: 36),
        title: const Text('Host übergeben?'),
        content: Text('„${p.name}“ wird Host und führt ${l.isOnline ? 'den Online-Raum (gleicher Code)' : 'einen eigenen WLAN-Raum'} '
            'weiter. Das laufende Spiel und ein offenes Turnier gehen mit.\n\n'
            'Dieses Gerät und alle anderen verbinden sich danach automatisch mit „${p.name}“ – ohne neue Freigabe.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Übergeben')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _handingOver = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final err = await LinkCoordinator.handOver(p.device);
    if (mounted) setState(() => _handingOver = false);
    messenger?.showSnackBar(SnackBar(
      content: Text(err ?? 'Host an „${p.name}“ übergeben – dieses Gerät verbindet sich jetzt dorthin.'),
    ));
  }

  Widget _leaveButton(String label) => SizedBox(
    height: 52,
    child: OutlinedButton.icon(
      onPressed: _leave,
      icon: const Icon(Icons.close_rounded),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      style: OutlinedButton.styleFrom(
        foregroundColor: C.danger,
        side: BorderSide(color: C.danger.withValues(alpha: 0.6)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}
