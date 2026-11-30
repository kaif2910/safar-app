import 'call_audio.dart';

void playRingBeep() {}
void playConnectTone() {}
void playEndTone() {}

class _StubRtcCallSession implements RtcCallSession {
  @override
  bool get hasLiveAudio => false;
  @override
  Future<String?> startCaller(void Function(String candidateJson) onIce) async => null;
  @override
  Future<String?> answerOffer(String offerSdp, void Function(String candidateJson) onIce) async => null;
  @override
  Future<void> applyAnswer(String answerSdp) async {}
  @override
  Future<void> addIceCandidate(String candidateJson) async {}
  @override
  void setMuted(bool muted) {}
  @override
  void setSpeaker(bool enabled) {}
  @override
  void dispose() {}
}

RtcCallSession createRtcCallSession() => _StubRtcCallSession();
