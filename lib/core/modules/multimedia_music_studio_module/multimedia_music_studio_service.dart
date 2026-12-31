import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'multimedia_music_studio_config.dart';
import 'multimedia_music_studio_contract.dart';

/// Estúdio Multimídia (áudio/música/vídeo multitrack) + Motor Completo de
/// Partituras Musicais (leitura/criação/transposição/exportação MIDI SMF0,
/// MusicXML 4.0, Notação ABC e síntese WAV polifônica) — Bloco B.
class MultimediaMusicStudioService extends ChangeNotifier
    implements MultimediaMusicStudioContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'multimedia_music_studio_module',
    blockCode: 'B',
    category: MatrizCoreCategories.blockBMultimediaAi,
    displayName: 'Estúdio Multimídia, Composição & Partituras (Bloco B)',
    description:
        'Timeline multitrack áudio/vídeo, síntese WAV polifônica e partituras completas (MIDI, MusicXML, ABC).',
    requiredCapabilities: [
      'multitrack_timeline',
      'wav_pcm_mixer',
      'sheet_music_notation',
      'midi_musicxml_abc_export',
    ],
    defaultCredentialsSchema: {
      'default_bpm': '112',
      'default_time_signature': '4/4',
      'default_sample_rate': '22050',
      'default_key_signature': 'C',
      'max_tracks': '16',
      'ai_music_endpoint': '',
    },
  );

  MultimediaMusicStudioConfig _cfg = const MultimediaMusicStudioConfig();
  bool _initialized = false;
  final AudioPlayer _player = AudioPlayer();
  Timer? _cursorTimer;
  bool _isPlayingScore = false;
  int _activeNoteIndex = -1;
  String? _lastExportPath;

  late MusicScoreProject _score;
  final List<StudioTrack> _tracks = [];

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  MusicScoreProject get activeScore => _score;

  @override
  List<StudioTrack> get timelineTracks => List.unmodifiable(_tracks);

  @override
  int get activeNoteIndex => _activeNoteIndex;

  @override
  bool get isPlayingScore => _isPlayingScore;

  String? get lastExportPath => _lastExportPath;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = MultimediaMusicStudioConfig.fromMatriz(config);
    final tsParts = _cfg.defaultTimeSignature.split('/');
    final beatsPerMeasure = int.tryParse(tsParts.first) ?? 4;
    final beatUnit = tsParts.length > 1 ? (int.tryParse(tsParts[1]) ?? 4) : 4;

    _score = MusicScoreProject(
      projectId: 'score_matriz_01',
      title: 'Tema Matriz Studio',
      bpm: _cfg.defaultBpm,
      beatsPerMeasure: beatsPerMeasure,
      beatUnit: beatUnit,
      keySignature: _cfg.defaultKeySignature,
      clef: ClefType.treble,
      notes: const [
        MusicalNoteEvent(noteId: 'n1', midiNote: 60, duration: NoteDuration.quarter),
        MusicalNoteEvent(noteId: 'n2', midiNote: 64, duration: NoteDuration.quarter),
        MusicalNoteEvent(noteId: 'n3', midiNote: 67, duration: NoteDuration.quarter),
        MusicalNoteEvent(noteId: 'n4', midiNote: 72, duration: NoteDuration.quarter),
        MusicalNoteEvent(noteId: 'n5', midiNote: 71, duration: NoteDuration.eighth),
        MusicalNoteEvent(noteId: 'n6', midiNote: 69, duration: NoteDuration.eighth),
        MusicalNoteEvent(noteId: 'n7', midiNote: 67, duration: NoteDuration.half),
      ],
    );

    _tracks
      ..clear()
      ..addAll([
        const StudioTrack(
          trackId: 'trk_melody',
          name: 'Melodia Sintetizada (Partitura)',
          kind: StudioTrackKind.musicInstrument,
          gain: 1.0,
          clips: [
            TimelineClip(
              clipId: 'clip_score_1',
              title: 'Tema Principal',
              startAtMs: 0,
              trimStartMs: 0,
              trimEndMs: 4200,
            ),
          ],
        ),
        const StudioTrack(
          trackId: 'trk_pad',
          name: 'Base Harmônica / Acompanhamento',
          kind: StudioTrackKind.audio,
          gain: 0.55,
          clips: [
            TimelineClip(
              clipId: 'clip_pad_1',
              title: 'Acorde C-G-Am-F',
              startAtMs: 0,
              trimStartMs: 0,
              trimEndMs: 4200,
            ),
          ],
        ),
      ]);

    _player.onPlayerComplete.listen((_) {
      _isPlayingScore = false;
      _activeNoteIndex = -1;
      _cursorTimer?.cancel();
      notifyListeners();
    });

    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = MultimediaMusicStudioConfig.fromMatriz(config);
    notifyListeners();
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? '${_score.notes.length} notas • ${_tracks.length} faixas • ${_score.bpm} BPM'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'bpm': _score.bpm,
        'notes_count': _score.notes.length,
        'tracks_count': _tracks.length,
        'time_signature': '${_score.beatsPerMeasure}/${_score.beatUnit}',
      },
    );
  }

  @override
  void addNote(MusicalNoteEvent note) {
    _score = MusicScoreProject(
      projectId: _score.projectId,
      title: _score.title,
      composer: _score.composer,
      bpm: _score.bpm,
      beatsPerMeasure: _score.beatsPerMeasure,
      beatUnit: _score.beatUnit,
      keySignature: _score.keySignature,
      clef: _score.clef,
      notes: [..._score.notes, note],
    );
    notifyListeners();
  }

  @override
  void removeLastNote() {
    if (_score.notes.isEmpty) return;
    _score = MusicScoreProject(
      projectId: _score.projectId,
      title: _score.title,
      composer: _score.composer,
      bpm: _score.bpm,
      beatsPerMeasure: _score.beatsPerMeasure,
      beatUnit: _score.beatUnit,
      keySignature: _score.keySignature,
      clef: _score.clef,
      notes: _score.notes.sublist(0, _score.notes.length - 1),
    );
    notifyListeners();
  }

  @override
  void clearScore() {
    _score = MusicScoreProject(
      projectId: _score.projectId,
      title: _score.title,
      composer: _score.composer,
      bpm: _score.bpm,
      beatsPerMeasure: _score.beatsPerMeasure,
      beatUnit: _score.beatUnit,
      keySignature: _score.keySignature,
      clef: _score.clef,
      notes: const [],
    );
    notifyListeners();
  }

  @override
  void setTempoBpm(int bpm) {
    _score = MusicScoreProject(
      projectId: _score.projectId,
      title: _score.title,
      composer: _score.composer,
      bpm: bpm.clamp(40, 240),
      beatsPerMeasure: _score.beatsPerMeasure,
      beatUnit: _score.beatUnit,
      keySignature: _score.keySignature,
      clef: _score.clef,
      notes: _score.notes,
    );
    notifyListeners();
  }

  @override
  void setTimeSignature(int beatsPerMeasure, int beatUnit) {
    _score = MusicScoreProject(
      projectId: _score.projectId,
      title: _score.title,
      composer: _score.composer,
      bpm: _score.bpm,
      beatsPerMeasure: beatsPerMeasure.clamp(2, 12),
      beatUnit: beatUnit,
      keySignature: _score.keySignature,
      clef: _score.clef,
      notes: _score.notes,
    );
    notifyListeners();
  }

  @override
  void transposeScore(int semitones) {
    _score = MusicScoreProject(
      projectId: _score.projectId,
      title: _score.title,
      composer: _score.composer,
      bpm: _score.bpm,
      beatsPerMeasure: _score.beatsPerMeasure,
      beatUnit: _score.beatUnit,
      keySignature: _score.keySignature,
      clef: _score.clef,
      notes: _score.notes.map((n) => n.transpose(semitones)).toList(),
    );
    notifyListeners();
  }

  @override
  void addTimelineTrack(StudioTrack track) {
    if (_tracks.length >= _cfg.maxTracks) return;
    _tracks.add(track);
    notifyListeners();
  }

  @override
  void trimClip(String trackId, String clipId, int trimStartMs, int trimEndMs) {
    final tIdx = _tracks.indexWhere((t) => t.trackId == trackId);
    if (tIdx < 0) return;
    final tr = _tracks[tIdx];
    final nextClips = tr.clips.map((c) {
      if (c.clipId != clipId) return c;
      return TimelineClip(
        clipId: c.clipId,
        title: c.title,
        mediaPath: c.mediaPath,
        startAtMs: c.startAtMs,
        trimStartMs: trimStartMs.clamp(0, trimEndMs - 100),
        trimEndMs: trimEndMs,
        playbackRate: c.playbackRate,
      );
    }).toList();
    _tracks[tIdx] = StudioTrack(
      trackId: tr.trackId,
      name: tr.name,
      kind: tr.kind,
      gain: tr.gain,
      pan: tr.pan,
      muted: tr.muted,
      solo: tr.solo,
      clips: nextClips,
    );
    notifyListeners();
  }

  @override
  String exportTimelineProjectJson() {
    return jsonEncode({
      'project': _score.title,
      'bpm': _score.bpm,
      'time_signature': '${_score.beatsPerMeasure}/${_score.beatUnit}',
      'tracks': _tracks.map((t) => t.toJson()).toList(),
      'abc': exportScoreToAbc(),
    });
  }

  /// Codifica partitura como Standard MIDI File Format 0 (SMF0) válido em bytes.
  @override
  Uint8List exportScoreToMidiBytes() {
    const int ppqn = 480;
    final int usPerBeat = (60000000 / _score.bpm).round();
    final trackEvents = <int>[];

    void writeVarLen(int val) {
      var buffer = val & 0x7F;
      var v = val >> 7;
      final bytes = <int>[buffer];
      while (v > 0) {
        bytes.add((v & 0x7F) | 0x80);
        v >>= 7;
      }
      for (int i = bytes.length - 1; i >= 0; i--) {
        trackEvents.add(bytes[i]);
      }
    }

    // Meta Set Tempo: FF 51 03 tt tt tt
    trackEvents.addAll([
      0x00, 0xFF, 0x51, 0x03,
      (usPerBeat >> 16) & 0xFF,
      (usPerBeat >> 8) & 0xFF,
      usPerBeat & 0xFF,
    ]);
    // Meta Time Signature: FF 58 04 nn dd cc bb
    final dd = _score.beatUnit == 8 ? 3 : (_score.beatUnit == 2 ? 1 : 2);
    trackEvents.addAll([0x00, 0xFF, 0x58, 0x04, _score.beatsPerMeasure, dd, 24, 8]);

    int pendingRestTicks = 0;
    for (final note in _score.notes) {
      final ticks = (note.duration.beats * ppqn).round().clamp(60, ppqn * 8);
      if (note.isRest || note.midiNote <= 0) {
        pendingRestTicks += ticks;
        continue;
      }
      writeVarLen(pendingRestTicks);
      pendingRestTicks = 0;
      trackEvents.addAll([0x90, note.midiNote.clamp(0, 127), note.velocity.clamp(1, 127)]);
      writeVarLen(ticks);
      trackEvents.addAll([0x80, note.midiNote.clamp(0, 127), 0x00]);
    }
    // Meta End of Track: FF 2F 00
    trackEvents.addAll([0x00, 0xFF, 0x2F, 0x00]);

    final trackLen = trackEvents.length;
    return Uint8List.fromList([
      // MThd
      0x4D, 0x54, 0x68, 0x64,
      0x00, 0x00, 0x00, 0x06,
      0x00, 0x00, // Format 0
      0x00, 0x01, // 1 Track
      (ppqn >> 8) & 0xFF, ppqn & 0xFF,
      // MTrk
      0x4D, 0x54, 0x72, 0x6B,
      (trackLen >> 24) & 0xFF,
      (trackLen >> 16) & 0xFF,
      (trackLen >> 8) & 0xFF,
      trackLen & 0xFF,
      ...trackEvents,
    ]);
  }

  /// Exporta a partitura completa para MusicXML 4.0 padrão de mercado.
  @override
  String exportScoreToMusicXml() {
    final buf = StringBuffer();
    buf.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    buf.writeln('<score-partwise version="4.0">');
    buf.writeln('  <work><work-title>${_xmlEsc(_score.title)}</work-title></work>');
    buf.writeln('  <identification><creator type="composer">${_xmlEsc(_score.composer)}</creator></identification>');
    buf.writeln('  <part-list><score-part id="P1"><part-name>Principal</part-name></score-part></part-list>');
    buf.writeln('  <part id="P1">');

    double measureAccum = 0.0;
    int measureNum = 1;
    final maxPerMeasure = _score.beatsPerMeasure.toDouble();

    void openMeasure(int num, {bool first = false}) {
      buf.writeln('    <measure number="$num">');
      if (first) {
        buf.writeln('      <attributes>');
        buf.writeln('        <divisions>4</divisions>');
        buf.writeln('        <key><fifths>0</fifths></key>');
        buf.writeln('        <time><beats>${_score.beatsPerMeasure}</beats><beat-type>${_score.beatUnit}</beat-type></time>');
        buf.writeln('        <clef><sign>${_score.clef == ClefType.bass ? 'F' : 'G'}</sign><line>${_score.clef == ClefType.bass ? 4 : 2}</line></clef>');
        buf.writeln('      </attributes>');
        buf.writeln('      <direction placement="above"><sound tempo="${_score.bpm}"/></direction>');
      }
    }

    openMeasure(measureNum, first: true);
    for (final n in _score.notes) {
      if (measureAccum >= maxPerMeasure) {
        buf.writeln('    </measure>');
        measureNum++;
        measureAccum = 0.0;
        openMeasure(measureNum);
      }
      final xmlDur = (n.duration.beats * 4).round().clamp(1, 16);
      buf.writeln('      <note>');
      if (n.isRest || n.midiNote <= 0) {
        buf.writeln('        <rest/>');
      } else {
        buf.writeln('        <pitch>');
        buf.writeln('          <step>${n.stepLetter}</step>');
        if (n.alterSemitones != 0) {
          buf.writeln('          <alter>${n.alterSemitones}</alter>');
        }
        buf.writeln('          <octave>${n.octaveNumber}</octave>');
        buf.writeln('        </pitch>');
      }
      buf.writeln('        <duration>$xmlDur</duration>');
      buf.writeln('        <type>${n.duration.musicXmlType}</type>');
      buf.writeln('      </note>');
      measureAccum += n.duration.beats;
    }
    buf.writeln('    </measure>');
    buf.writeln('  </part>');
    buf.writeln('</score-partwise>');
    return buf.toString();
  }

  /// Exporta a partitura em Notação ABC compatível com leitores web/desktop.
  @override
  String exportScoreToAbc() {
    final buf = StringBuffer();
    buf.writeln('X:1');
    buf.writeln('T:${_score.title}');
    buf.writeln('C:${_score.composer}');
    buf.writeln('M:${_score.beatsPerMeasure}/${_score.beatUnit}');
    buf.writeln('L:1/4');
    buf.writeln('Q:1/4=${_score.bpm}');
    buf.writeln('K:${_score.keySignature}');

    double beats = 0.0;
    for (final n in _score.notes) {
      buf.write(_noteToAbcToken(n));
      buf.write(' ');
      beats += n.duration.beats;
      if (beats >= _score.beatsPerMeasure) {
        buf.write('| ');
        beats = 0.0;
      }
    }
    buf.writeln('|]');
    return buf.toString();
  }

  String _noteToAbcToken(MusicalNoteEvent n) {
    final durSuffix = switch (n.duration) {
      NoteDuration.whole => '4',
      NoteDuration.half => '2',
      NoteDuration.quarter => '',
      NoteDuration.eighth => '/2',
      NoteDuration.sixteenth => '/4',
    };
    if (n.isRest || n.midiNote <= 0) return 'z$durSuffix';
    const baseLetters = ['C', '^C', 'D', '^D', 'E', 'F', '^F', 'G', '^G', 'A', '^A', 'B'];
    final pc = n.midiNote % 12;
    final oct = (n.midiNote ~/ 12) - 1;
    var sym = baseLetters[pc];
    if (oct >= 5) {
      sym = sym.toLowerCase();
      if (oct > 5) sym += "'" * (oct - 5);
    } else if (oct < 4) {
      sym += ',' * (4 - oct);
    }
    return '$sym$durSuffix';
  }

  @override
  void importFromAbc(String abcText) {
    final parsedNotes = <MusicalNoteEvent>[];
    int bpm = _score.bpm;
    String title = _score.title;

    for (final rawLine in abcText.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('%')) continue;
      if (line.startsWith('T:')) {
        title = line.substring(2).trim();
        continue;
      }
      if (line.startsWith('Q:')) {
        final m = RegExp(r'=\s*(\d+)').firstMatch(line);
        if (m != null) bpm = int.tryParse(m.group(1)!) ?? bpm;
        continue;
      }
      if (RegExp(r'^[A-Za-z]:').hasMatch(line)) continue;

      final matches = RegExp(r"(\^?[_]?[A-Ga-gz])([,']*)(\d+|/\d+)?").allMatches(line);
      int idx = 0;
      for (final m in matches) {
        final token = m.group(1)!;
        final mods = m.group(2) ?? '';
        final len = m.group(3) ?? '';
        final dur = switch (len) {
          '4' => NoteDuration.whole,
          '2' => NoteDuration.half,
          '/2' => NoteDuration.eighth,
          '/4' => NoteDuration.sixteenth,
          _ => NoteDuration.quarter,
        };
        if (token.toLowerCase() == 'z') {
          parsedNotes.add(MusicalNoteEvent(
            noteId: 'abc_${idx++}',
            midiNote: 0,
            duration: dur,
            isRest: true,
          ));
          continue;
        }
        final sharp = token.startsWith('^') ? 1 : (token.startsWith('_') ? -1 : 0);
        final ch = token.replaceAll(RegExp(r'[\^_]'), '');
        final isLower = ch == ch.toLowerCase();
        const map = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
        final pc = map[ch.toUpperCase()] ?? 0;
        int octave = isLower ? 5 : 4;
        octave += "'".allMatches(mods).length;
        octave -= ','.allMatches(mods).length;
        final midi = ((octave + 1) * 12 + pc + sharp).clamp(21, 108);
        parsedNotes.add(MusicalNoteEvent(
          noteId: 'abc_${idx++}',
          midiNote: midi,
          duration: dur,
        ));
      }
    }

    if (parsedNotes.isNotEmpty) {
      _score = MusicScoreProject(
        projectId: _score.projectId,
        title: title,
        composer: _score.composer,
        bpm: bpm,
        beatsPerMeasure: _score.beatsPerMeasure,
        beatUnit: _score.beatUnit,
        keySignature: _score.keySignature,
        clef: _score.clef,
        notes: parsedNotes,
      );
      notifyListeners();
    }
  }

  @override
  void importFromMusicXml(String xmlText) {
    final parsed = <MusicalNoteEvent>[];
    final noteBlocks = RegExp(r'<note>([\s\S]*?)</note>').allMatches(xmlText);
    int idx = 0;
    for (final nb in noteBlocks) {
      final body = nb.group(1) ?? '';
      final typeMatch = RegExp(r'<type>([^<]+)</type>').firstMatch(body);
      final typeStr = (typeMatch?.group(1) ?? 'quarter').trim();
      final dur = NoteDuration.values.firstWhere(
        (d) => d.musicXmlType == typeStr,
        orElse: () => NoteDuration.quarter,
      );
      if (body.contains('<rest')) {
        parsed.add(MusicalNoteEvent(
          noteId: 'xml_${idx++}',
          midiNote: 0,
          duration: dur,
          isRest: true,
        ));
        continue;
      }
      final step = (RegExp(r'<step>([A-G])</step>').firstMatch(body)?.group(1) ?? 'C');
      final oct = int.tryParse(
            RegExp(r'<octave>(\d+)</octave>').firstMatch(body)?.group(1) ?? '4',
          ) ??
          4;
      final alter = int.tryParse(
            RegExp(r'<alter>(-?\d+)</alter>').firstMatch(body)?.group(1) ?? '0',
          ) ??
          0;
      const map = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
      final midi = ((oct + 1) * 12 + (map[step] ?? 0) + alter).clamp(21, 108);
      parsed.add(MusicalNoteEvent(
        noteId: 'xml_${idx++}',
        midiNote: midi,
        duration: dur,
      ));
    }

    if (parsed.isNotEmpty) {
      _score = MusicScoreProject(
        projectId: _score.projectId,
        title: _score.title,
        composer: _score.composer,
        bpm: _score.bpm,
        beatsPerMeasure: _score.beatsPerMeasure,
        beatUnit: _score.beatUnit,
        keySignature: _score.keySignature,
        clef: _score.clef,
        notes: parsed,
      );
      notifyListeners();
    }
  }

  /// Sintetiza as notas da partitura + harmonia multitrack em PCM WAV 16-bit.
  @override
  Uint8List synthesizeMultitrackWavBytes() {
    final rate = _cfg.defaultSampleRate;
    final secPerBeat = 60.0 / _score.bpm;
    final anySolo = _tracks.any((t) => t.solo);
    final melodyMuted = _tracks.isNotEmpty &&
        (_tracks.first.muted || (anySolo && !_tracks.first.solo));
    final padTrack = _tracks.length > 1 ? _tracks[1] : null;
    final padActive =
        padTrack != null && !padTrack.muted && (!anySolo || padTrack.solo);

    final pcm = <int>[];
    for (final note in _score.notes) {
      final durSec = note.duration.beats * secPerBeat;
      final count = math.max(1, (rate * durSec).round());
      final freq = note.frequencyHz;
      final padFreq = freq > 0 ? freq * 0.5 : 130.81; // oitava grave suave
      for (int i = 0; i < count; i++) {
        final t = i / rate;
        final attack = math.min(1.0, i / (rate * 0.015));
        final release = math.min(1.0, (count - i) / (rate * 0.04));
        final env = attack * release;

        double mix = 0.0;
        if (!melodyMuted && freq > 0) {
          // Timbre rico (fundamental + 2º e 3º harmônicos)
          final tone = math.sin(2 * math.pi * freq * t) * 0.65 +
              math.sin(4 * math.pi * freq * t) * 0.22 +
              math.sin(6 * math.pi * freq * t) * 0.13;
          mix += tone * (note.velocity / 127.0) * env * 0.65;
        }
        if (padActive) {
          mix += math.sin(2 * math.pi * padFreq * t) * padTrack.gain * 0.22;
        }
        pcm.add((mix * 28000).round().clamp(-32767, 32767));
      }
    }

    final dataLen = pcm.length * 2;
    final hdr = ByteData(44 + dataLen);
    void w(int off, String s) {
      for (int i = 0; i < s.length; i++) {
        hdr.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    w(0, 'RIFF');
    hdr.setUint32(4, 36 + dataLen, Endian.little);
    w(8, 'WAVE');
    w(12, 'fmt ');
    hdr.setUint32(16, 16, Endian.little);
    hdr.setUint16(20, 1, Endian.little);
    hdr.setUint16(22, 1, Endian.little);
    hdr.setUint32(24, rate, Endian.little);
    hdr.setUint32(28, rate * 2, Endian.little);
    hdr.setUint16(32, 2, Endian.little);
    hdr.setUint16(34, 16, Endian.little);
    w(36, 'data');
    hdr.setUint32(40, dataLen, Endian.little);
    for (int i = 0; i < pcm.length; i++) {
      hdr.setInt16(44 + i * 2, pcm[i], Endian.little);
    }
    return hdr.buffer.asUint8List();
  }

  Future<String?> saveAllFormatsToDisk() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final wavFile = File('${dir.path}/partitura_mix_$ts.wav');
      final midFile = File('${dir.path}/partitura_$ts.mid');
      final xmlFile = File('${dir.path}/partitura_$ts.musicxml');
      final abcFile = File('${dir.path}/partitura_$ts.abc');

      await wavFile.writeAsBytes(synthesizeMultitrackWavBytes(), flush: true);
      await midFile.writeAsBytes(exportScoreToMidiBytes(), flush: true);
      await xmlFile.writeAsString(exportScoreToMusicXml(), flush: true);
      await abcFile.writeAsString(exportScoreToAbc(), flush: true);

      _lastExportPath = dir.path;
      notifyListeners();
      return dir.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> playScorePreview() async {
    if (!isEnabled || _score.notes.isEmpty) return;
    await stopPlayback();
    final wavBytes = synthesizeMultitrackWavBytes();
    _isPlayingScore = true;
    _activeNoteIndex = 0;
    notifyListeners();

    final secPerBeat = 60.0 / _score.bpm;
    int idx = 0;
    void scheduleNextCursor() {
      if (!_isPlayingScore || idx >= _score.notes.length) return;
      _activeNoteIndex = idx;
      notifyListeners();
      final ms = (_score.notes[idx].duration.beats * secPerBeat * 1000).round();
      idx++;
      _cursorTimer = Timer(Duration(milliseconds: ms), scheduleNextCursor);
    }

    scheduleNextCursor();
    try {
      await _player.play(BytesSource(wavBytes));
    } catch (_) {
      await stopPlayback();
    }
  }

  @override
  Future<void> stopPlayback() async {
    _cursorTimer?.cancel();
    _cursorTimer = null;
    _isPlayingScore = false;
    _activeNoteIndex = -1;
    try {
      await _player.stop();
    } catch (_) {}
    notifyListeners();
  }

  String _xmlEsc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  @override
  Future<void> dispose() async {
    _cursorTimer?.cancel();
    await _player.dispose();
    super.dispose();
  }
}
