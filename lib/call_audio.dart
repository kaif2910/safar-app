import 'call_audio_stub.dart'
    if (dart.library.js_interop) 'call_audio_web.dart'
    if (dart.library.io) 'call_audio_io.dart' as impl;

void playRingBeep() => impl.playRingBeep();
void playConnectTone() => impl.playConnectTone();
void playEndTone() => impl.playEndTone();

abstract class RtcCallSession {
  bool get hasLiveAudio;
  Future<String?> startCaller(void Function(String candidateJson) onIce);
  Future<String?> answerOffer(String offerSdp, void Function(String candidateJson) onIce);
  Future<void> applyAnswer(String answerSdp);
  Future<void> addIceCandidate(String candidateJson);
  void setMuted(bool muted);
  void setSpeaker(bool enabled);
  void dispose();
}

RtcCallSession createRtcCallSession() => impl.createRtcCallSession();
