import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:just_audio/just_audio.dart';

const Duration kMaxVoiceDuration = Duration(seconds: 60);

class SosVoiceService {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  String? _currentRecordingPath;
  bool _isRecording = false;
  bool get isRecording => _isRecording;

  Future<bool> startRecording(String senderId) async {
    try {
      final bool hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        debugPrint('SosVoiceService: microphone permission denied');
        return false;
      }

      final Directory tmp = await getTemporaryDirectory();
      _currentRecordingPath = path.join(tmp.path, 'sos_voice_$senderId.m4a');

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          noiseSuppress: true,
          echoCancel: true,
        ),
        path: _currentRecordingPath!,
      );

      _isRecording = true;
      debugPrint('SosVoiceService: recording started → $_currentRecordingPath');
      return true;
    } catch (e) {
      debugPrint('SosVoiceService: start error: $e');
      return false;
    }
  }

  Future<File?> stopRecording() async {
    try {
      final String? filePath = await _recorder.stop();
      _isRecording = false;
      if (filePath == null) return null;
      final File file = File(filePath);
      final int size = await file.length();
      debugPrint('SosVoiceService: recorded ${(size / 1024).toStringAsFixed(1)} KB');
      return file;
    } catch (e) {
      debugPrint('SosVoiceService: stop error: $e');
      _isRecording = false;
      return null;
    }
  }

  Future<String?> uploadRecording({
    required File file,
    required String senderId,
  }) async {
    try {
      final String fileName = 'sos_voice_${senderId}_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final Reference ref = FirebaseStorage.instance
          .ref()
          .child('sos_voice')
          .child(senderId)
          .child(fileName);

      final UploadTask task = ref.putFile(
        file,
        SettableMetadata(contentType: 'audio/m4a'),
      );

      final TaskSnapshot snapshot = await task.timeout(const Duration(seconds: 60));
      final String url = await snapshot.ref.getDownloadURL();

      await _saveUrlToFirestore(senderId, url);
      debugPrint('SosVoiceService: uploaded → $url');
      return url;
    } catch (e) {
      debugPrint('SosVoiceService: upload error: $e');
      return null;
    }
  }

  Future<void> _saveUrlToFirestore(String senderId, String url) async {
    try {
      await FirebaseFirestore.instance
          .collection('sos_alerts')
          .doc(senderId)
          .update({'voice_url': url});
    } catch (e) {
      debugPrint('SosVoiceService: Firestore error: $e');
    }
  }

  Future<void> deleteVoiceRecording(String senderId) async {
    try {
      final ListResult result = await FirebaseStorage.instance
          .ref()
          .child('sos_voice')
          .child(senderId)
          .listAll();
      for (final Reference ref in result.items) {
        await ref.delete();
      }
      await FirebaseFirestore.instance
          .collection('sos_alerts')
          .doc(senderId)
          .update({'voice_url': FieldValue.delete()});
    } catch (e) {
      debugPrint('SosVoiceService: delete error: $e');
    }
  }

  Future<void> deleteLocalRecording() async {
    try {
      if (_currentRecordingPath != null) {
        final File f = File(_currentRecordingPath!);
        if (await f.exists()) await f.delete();
        _currentRecordingPath = null;
      }
    } catch (e) {
      debugPrint('SosVoiceService: delete local error: $e');
    }
  }

  Future<void> playFromUrl(String url) async {
    try {
      await _player.setUrl(url);
      await _player.play();
    } catch (e) {
      debugPrint('SosVoiceService: play error: $e');
    }
  }

  Future<void> stopPlayback() async {
    try {
      await _player.stop();
    } catch (e) {
      debugPrint('SosVoiceService: stop playback error: $e');
    }
  }

  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Duration? get duration => _player.duration;

  Stream<String?> voiceUrlStream(String senderId) {
    return FirebaseFirestore.instance
        .collection('sos_alerts')
        .doc(senderId)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return null;
      return doc.data()?['voice_url'] as String?;
    });
  }

  void dispose() {
    _recorder.dispose();
    _player.dispose();
  }
}
