import 'dart:typed_data';
import '../matriz_module_contract.dart';

enum ClefType {
  treble,
  bass,
  percussion,
}

enum NoteDuration {
  whole(4.0, 'whole', 1),
  half(2.0, 'half', 2),
  quarter(1.0, 'quarter', 4),
  eighth(0.5, 'eighth', 8),
  sixteenth(0.25, '16th', 16);

  final double beats;
  final String musicXmlType;
  final int divisionsDenominator;
  const NoteDuration(this.beats, this.musicXmlType, this.divisionsDenominator);
}

enum StudioTrackKind {
  audio,
  musicInstrument,
  videoOverlay,
}

class MusicalNoteEvent {
  final String noteId;
  final int midiNote; // 0 = pausa (rest), 60 = C4
  final NoteDuration duration;
  final int velocity; // 1..127
  final bool isRest;
  final String? lyric;

  const MusicalNoteEvent({
    required this.noteId,
    required this.midiNote,
    this.duration = NoteDuration.quarter,
    this.velocity = 96,
    this.isRest = false,
    this.lyric,
  });

  String get pitchName {
    if (isRest || midiNote <= 0) return 'REST';
    const names = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    final octave = (midiNote ~/ 12) - 1;
    return '${names[midiNote % 12]}$octave';
  }

  String get stepLetter {
    if (isRest || midiNote <= 0) return 'Z';
    const steps = ['C', 'C', 'D', 'D', 'E', 'F', 'F', 'G', 'G', 'A', 'A', 'B'];
    return steps[midiNote % 12];
  }

  int get alterSemitones {
    if (isRest || midiNote <= 0) return 0;
    const alters = [0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0];
    return alters[midiNote % 12];
  }

  int get octaveNumber => (midiNote ~/ 12) - 1;

  double get frequencyHz {
    if (isRest || midiNote <= 0) return 0.0;
    return 440.0 * _pow2((midiNote - 69) / 12.0);
  }

  static double _pow2(double exp) {
    // exp(x * ln(2))
    double x = exp * 0.6931471805599453;
    double sum = 1.0;
    double term = 1.0;
    for (int i = 1; i <= 14; i++) {
      term *= x / i;
      sum += term;
    }
    return sum;
  }

  MusicalNoteEvent transpose(int semitones) {
    if (isRest) return this;
    return MusicalNoteEvent(
      noteId: noteId,
      midiNote: (midiNote + semitones).clamp(21, 108),
      duration: duration,
      velocity: velocity,
      isRest: isRest,
      lyric: lyric,
    );
  }
}

class TimelineClip {
  final String clipId;
  final String title;
  final String mediaPath;
  final int startAtMs;
  final int trimStartMs;
  final int trimEndMs;
  final double playbackRate;

  const TimelineClip({
    required this.clipId,
    required this.title,
    this.mediaPath = '',
    this.startAtMs = 0,
    this.trimStartMs = 0,
    this.trimEndMs = 4000,
    this.playbackRate = 1.0,
  });

  int get effectiveDurationMs =>
      ((trimEndMs - trimStartMs) / playbackRate).round().clamp(100, 3600000);

  Map<String, dynamic> toJson() => {
        'clip_id': clipId,
        'title': title,
        'media_path': mediaPath,
        'start_at_ms': startAtMs,
        'trim_start_ms': trimStartMs,
        'trim_end_ms': trimEndMs,
        'playback_rate': playbackRate,
      };
}

class StudioTrack {
  final String trackId;
  final String name;
  final StudioTrackKind kind;
  final double gain; // 0.0..1.5
  final double pan; // -1.0..1.0
  final bool muted;
  final bool solo;
  final List<TimelineClip> clips;

  const StudioTrack({
    required this.trackId,
    required this.name,
    required this.kind,
    this.gain = 1.0,
    this.pan = 0.0,
    this.muted = false,
    this.solo = false,
    this.clips = const [],
  });

  Map<String, dynamic> toJson() => {
        'track_id': trackId,
        'name': name,
        'kind': kind.name,
        'gain': gain,
        'pan': pan,
        'muted': muted,
        'solo': solo,
        'clips': clips.map((c) => c.toJson()).toList(),
      };
}

class MusicScoreProject {
  final String projectId;
  final String title;
  final String composer;
  final int bpm;
  final int beatsPerMeasure;
  final int beatUnit;
  final String keySignature;
  final ClefType clef;
  final List<MusicalNoteEvent> notes;

  const MusicScoreProject({
    required this.projectId,
    required this.title,
    this.composer = 'Matriz Studio',
    this.bpm = 112,
    this.beatsPerMeasure = 4,
    this.beatUnit = 4,
    this.keySignature = 'C',
    this.clef = ClefType.treble,
    this.notes = const [],
  });
}

abstract class MultimediaMusicStudioContract extends MatrizCoreModuleContract {
  MusicScoreProject get activeScore;
  List<StudioTrack> get timelineTracks;
  int get activeNoteIndex;
  bool get isPlayingScore;

  void addNote(MusicalNoteEvent note);
  void removeLastNote();
  void clearScore();
  void setTempoBpm(int bpm);
  void setTimeSignature(int beatsPerMeasure, int beatUnit);
  void transposeScore(int semitones);

  void addTimelineTrack(StudioTrack track);
  void trimClip(String trackId, String clipId, int trimStartMs, int trimEndMs);
  String exportTimelineProjectJson();

  Uint8List exportScoreToMidiBytes();
  String exportScoreToMusicXml();
  String exportScoreToAbc();
  void importFromAbc(String abcText);
  void importFromMusicXml(String xmlText);
  Uint8List synthesizeMultitrackWavBytes();
  Future<void> playScorePreview();
  Future<void> stopPlayback();
}
