import 'package:flutter/foundation.dart';
import 'meeting_data.dart';
import 'meeting_repository.dart';

class MeetingController extends ChangeNotifier {
  MeetingController(this.repository, MeetingDetail meeting)
    : snapshot = repository.read(meeting);
  final MeetingRepository repository;
  MeetingSnapshot snapshot;
  bool registrationBusy = false;
  bool commentBusy = false;
  bool _alive = true;
  String? registrationError;
  String? commentError;
  String _message(Object error) => error is MeetingRequestException
      ? error.message
      : '처리하지 못했어요. 다시 시도해 주세요.';

  Future<bool> changeRegistration({required bool cancel}) async {
    if (registrationBusy) return false;
    registrationBusy = true;
    registrationError = null;
    notifyListeners();
    try {
      final result = await (cancel
          ? repository.cancel(snapshot.meeting)
          : repository.register(snapshot.meeting));
      if (_alive) {
        snapshot = snapshot.copy(
          participants: result.participants,
          registration: result.registration,
        );
      }
      return true;
    } catch (error) {
      if (_alive) registrationError = _message(error);
      return false;
    } finally {
      if (_alive) {
        registrationBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> saveComment(String body, {String? id, String? parentId}) =>
      _commentRequest(
        () => repository.saveComment(
          snapshot.meeting,
          body,
          id: id,
          parentId: parentId,
        ),
      );
  Future<bool> deleteComment(String id) =>
      _commentRequest(() => repository.deleteComment(snapshot.meeting, id));
  Future<bool> _commentRequest(
    Future<MeetingSnapshot> Function() request,
  ) async {
    if (commentBusy) return false;
    commentBusy = true;
    commentError = null;
    notifyListeners();
    try {
      final result = await request();
      if (_alive) snapshot = snapshot.copy(comments: result.comments);
      return true;
    } catch (error) {
      if (_alive) commentError = _message(error);
      return false;
    } finally {
      if (_alive) {
        commentBusy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
