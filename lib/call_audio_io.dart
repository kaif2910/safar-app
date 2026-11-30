import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'call_audio.dart';

const _channel = MethodChannel('in.safar.safar/call_audio');

void _invokeTone(String name) {
  if (!Platform.isAndroid) return;
  _channel.invokeMethod<void>('tone', {'name': name}).catchError((_) {});
}

void playRingBeep() => _invokeTone('ring');
void playConnectTone() => _invokeTone('connect');
void playEndTone() => _invokeTone('end');

class _IoRtcCallSession implements RtcCallSession {
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  bool _hasAudio = false;
  bool _remoteDescSet = false;
  final List<String> _pendingIce = [];

  @override
  bool get hasLiveAudio => _hasAudio;

  Future<void> _initPeer(void Function(String candidateJson) onIce) async {
    final config = <String, dynamic>{
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan',
    };
    final pc = await createPeerConnection(config);
    _pc = pc;

    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
      }
      _hasAudio = true;
      Helper.setSpeakerphoneOn(true).catchError((_) {});
    };

    pc.onAddStream = (MediaStream stream) {
      _remoteStream = stream;
      _hasAudio = true;
      Helper.setSpeakerphoneOn(true).catchError((_) {});
    };

    pc.onIceCandidate = (RTCIceCandidate cand) {
      final raw = cand.candidate;
      if (raw != null && raw.isNotEmpty) {
        onIce(
          jsonEncode({
            'candidate': raw,
            'sdpMid': cand.sdpMid,
            'sdpMLineIndex': cand.sdpMLineIndex,
          }),
        );
      }
    };

    try {
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      _localStream = stream;
      for (final track in stream.getAudioTracks()) {
        await pc.addTrack(track, stream);
      }
      _hasAudio = true;
    } catch (_) {
      try {
        await pc.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly),
        );
      } catch (_) {}
    }
  }

  @override
  Future<String?> startCaller(void Function(String candidateJson) onIce) async {
    try {
      await _initPeer(onIce);
      final offer = await _pc!.createOffer({'offerToReceiveAudio': true});
      await _pc!.setLocalDescription(offer);
      return offer.sdp;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> answerOffer(String offerSdp, void Function(String candidateJson) onIce) async {
    try {
      await _initPeer(onIce);
      await _pc!.setRemoteDescription(RTCSessionDescription(offerSdp, 'offer'));
      _remoteDescSet = true;
      for (final c in _pendingIce) {
        await addIceCandidate(c);
      }
      _pendingIce.clear();
      final answer = await _pc!.createAnswer({'offerToReceiveAudio': true});
      await _pc!.setLocalDescription(answer);
      return answer.sdp;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> applyAnswer(String answerSdp) async {
    if (_pc == null || _remoteDescSet) return;
    try {
      await _pc!.setRemoteDescription(RTCSessionDescription(answerSdp, 'answer'));
      _remoteDescSet = true;
      for (final c in _pendingIce) {
        await addIceCandidate(c);
      }
      _pendingIce.clear();
    } catch (_) {}
  }

  @override
  Future<void> addIceCandidate(String candidateJson) async {
    if (_pc == null) return;
    if (!_remoteDescSet) {
      _pendingIce.add(candidateJson);
      return;
    }
    try {
      final map = Map<String, dynamic>.from(jsonDecode(candidateJson));
      final cand = map['candidate'] as String? ?? '';
      if (cand.isEmpty) return;
      await _pc!.addCandidate(
        RTCIceCandidate(
          cand,
          map['sdpMid'] as String?,
          (map['sdpMLineIndex'] as num?)?.toInt(),
        ),
      );
    } catch (_) {}
  }

  @override
  void setMuted(bool muted) {
    final stream = _localStream;
    if (stream == null) return;
    for (final track in stream.getAudioTracks()) {
      track.enabled = !muted;
    }
  }

  @override
  void setSpeaker(bool enabled) {
    if (Platform.isAndroid || Platform.isIOS) {
      Helper.setSpeakerphoneOn(enabled).catchError((_) {});
    }
  }

  @override
  void dispose() {
    try {
      final local = _localStream;
      if (local != null) {
        for (final track in local.getTracks()) {
          track.stop();
        }
        local.dispose();
      }
      _remoteStream?.dispose();
      _pc?.close();
      _pc?.dispose();
    } catch (_) {}
    _localStream = null;
    _remoteStream = null;
    _pc = null;
  }
}

RtcCallSession createRtcCallSession() => _IoRtcCallSession();
