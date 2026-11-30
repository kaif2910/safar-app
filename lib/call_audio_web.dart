import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'call_audio.dart';

web.AudioContext? _ctx;

void _beep(double freq, int ms, {double gainVal = 0.08, int delayMs = 0}) {
  try {
    final ctx = _ctx ??= web.AudioContext();
    if (ctx.state == 'suspended') {
      ctx.resume().toDart.catchError((_) => null);
    }
    final start = ctx.currentTime + delayMs / 1000.0;
    final osc = ctx.createOscillator();
    final gain = ctx.createGain();
    osc.frequency.value = freq;
    gain.gain.setValueAtTime(gainVal, start);
    gain.gain.exponentialRampToValueAtTime(0.0001, start + ms / 1000.0);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(start);
    osc.stop(start + ms / 1000.0 + 0.02);
  } catch (_) {}
}

void playRingBeep() {
  _beep(440, 220, gainVal: 0.07);
  _beep(480, 220, gainVal: 0.07, delayMs: 240);
}

void playConnectTone() {
  _beep(523.25, 110, gainVal: 0.08);
  _beep(659.25, 160, gainVal: 0.08, delayMs: 110);
}

void playEndTone() {
  _beep(420, 110, gainVal: 0.07);
  _beep(320, 180, gainVal: 0.07, delayMs: 110);
}

class _WebRtcCallSession implements RtcCallSession {
  web.RTCPeerConnection? _pc;
  web.MediaStream? _localStream;
  web.HTMLAudioElement? _audioEl;
  bool _hasAudio = false;
  bool _remoteDescSet = false;
  final List<String> _pendingIce = [];

  @override
  bool get hasLiveAudio => _hasAudio;

  Future<void> _initPeer(void Function(String candidateJson) onIce) async {
    final config = web.RTCConfiguration(
      iceServers: [
        web.RTCIceServer(urls: 'stun:stun.l.google.com:19302'.toJS),
      ].toJS,
    );
    final pc = web.RTCPeerConnection(config);
    _pc = pc;

    final audioEl = web.HTMLAudioElement()
      ..autoplay = true
      ..style.display = 'none';
    _audioEl = audioEl;
    try {
      web.document.body?.appendChild(audioEl);
    } catch (_) {}

    pc.ontrack = (web.RTCTrackEvent e) {
      try {
        final streams = e.streams.toDart;
        final stream = streams.isNotEmpty ? streams.first : (web.MediaStream()..addTrack(e.track));
        audioEl.srcObject = stream;
        audioEl.play().toDart.catchError((_) => null);
        _hasAudio = true;
      } catch (_) {}
    }.toJS;

    pc.onicecandidate = (web.RTCPeerConnectionIceEvent e) {
      final cand = e.candidate;
      if (cand != null) {
        onIce(
          jsonEncode({
            'candidate': cand.candidate,
            'sdpMid': cand.sdpMid,
            'sdpMLineIndex': cand.sdpMLineIndex,
          }),
        );
      }
    }.toJS;

    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(audio: true.toJS))
          .toDart;
      _localStream = stream;
      for (final track in stream.getAudioTracks().toDart) {
        pc.addTrack(track, stream);
      }
      _hasAudio = true;
    } catch (_) {
      try {
        pc.addTransceiver('audio'.toJS, web.RTCRtpTransceiverInit(direction: 'recvonly'));
      } catch (_) {}
    }
  }

  @override
  Future<String?> startCaller(void Function(String candidateJson) onIce) async {
    try {
      await _initPeer(onIce);
      final offer = await _pc!.createOffer(web.RTCOfferOptions(offerToReceiveAudio: true)).toDart;
      if (offer == null) return null;
      await _pc!.setLocalDescription(web.RTCLocalSessionDescriptionInit(type: offer.type, sdp: offer.sdp)).toDart;
      return offer.sdp;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> answerOffer(String offerSdp, void Function(String candidateJson) onIce) async {
    try {
      await _initPeer(onIce);
      await _pc!.setRemoteDescription(web.RTCSessionDescriptionInit(type: 'offer', sdp: offerSdp)).toDart;
      _remoteDescSet = true;
      for (final c in _pendingIce) {
        await addIceCandidate(c);
      }
      _pendingIce.clear();
      final answer = await _pc!.createAnswer().toDart;
      if (answer == null) return null;
      await _pc!.setLocalDescription(web.RTCLocalSessionDescriptionInit(type: answer.type, sdp: answer.sdp)).toDart;
      return answer.sdp;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> applyAnswer(String answerSdp) async {
    if (_pc == null || _remoteDescSet) return;
    try {
      await _pc!.setRemoteDescription(web.RTCSessionDescriptionInit(type: 'answer', sdp: answerSdp)).toDart;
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
      await _pc!
          .addIceCandidate(
            web.RTCIceCandidateInit(
              candidate: map['candidate'] as String? ?? '',
              sdpMid: map['sdpMid'] as String?,
              sdpMLineIndex: (map['sdpMLineIndex'] as num?)?.toInt(),
            ),
          )
          .toDart;
    } catch (_) {}
  }

  @override
  void setMuted(bool muted) {
    final stream = _localStream;
    if (stream == null) return;
    for (final track in stream.getAudioTracks().toDart) {
      track.enabled = !muted;
    }
  }

  @override
  void setSpeaker(bool enabled) {}

  @override
  void dispose() {
    try {
      final stream = _localStream;
      if (stream != null) {
        for (final track in stream.getTracks().toDart) {
          track.stop();
        }
      }
      _audioEl?.pause();
      _audioEl?.srcObject = null;
      _audioEl?.remove();
      _pc?.close();
    } catch (_) {}
    _localStream = null;
    _audioEl = null;
    _pc = null;
  }
}

RtcCallSession createRtcCallSession() => _WebRtcCallSession();
