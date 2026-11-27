import 'package:flutter/foundation.dart';
import 'meeting_data.dart';
import 'meeting_repository.dart';
import '../../api/api_client.dart';

class MeetingController extends ChangeNotifier {
  MeetingController(this.repository, MeetingDetail meeting)
    : snapshot = repository.read(meeting) {
    if (repository.isRemote) reload();
  }
  final MeetingRepository repository;
  MeetingSnapshot snapshot;
  bool registrationBusy = false;
  bool commentBusy = false;
  bool _alive = true;
  String? registrationError;
  String? commentError;
  String? commentsLoadError;
  bool loading = false;
  String? loadError;
  Future<void> reload() async {
    if (loading) return;
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final result = await repository.load(snapshot.meeting);
      if (_alive) snapshot = result;
      if (repository.supportsComments) {
        try {
          final comments = await repository.loadComments(result.meeting);
          if (_alive) {
            snapshot = snapshot.copy(comments: comments.comments);
            commentsLoadError = null;
          }
        } catch (error) {
          if (_alive) commentsLoadError = _message(error);
        }
      }
    } catch (error) {
      if (_alive) loadError = _message(error);
    } finally {
      if (_alive) {
        loading = false;
        notifyListeners();
      }
    }
  }

  String _message(Object error) => error is MeetingRequestException
      ? error.message
      : '처리하지 못했어요. 다시 시도해 주세요.';

  Future<bool> changeRegistration({required bool cancel}) async {
    if (registrationBusy || loading || loadError != null) return false;
    registrationBusy = true;
    registrationError = null;
    notifyListeners();
    try {
      final result = await (cancel
          ? repository.cancel(snapshot.meeting)
          : repository.register(snapshot.meeting));
      if (_alive) {
        snapshot = snapshot.copy(
          meeting: result.meeting,
          participants: result.participants,
          registration: result.registration,
        );
      }
      return true;
    } catch (error) {
      bool refreshed = false;
      if (repository.isRemote && error is ApiException && error.status == 409) {
        try {
          final fresh = await repository.load(snapshot.meeting);
          if (_alive) {
            snapshot = fresh;
            refreshed = true;
          }
        } catch (_) {}
      }
      if (_alive) {
        registrationError =
            refreshed &&
                error is ApiException &&
                error.code == 'REGISTRATION_CHANGED'
            ? '신청 정보가 변경되어 최신 상태를 불러왔어요. 내용을 확인한 뒤 다시 취소해 주세요.'
            : _message(error);
      }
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
    if (commentBusy || loading || loadError != null) return false;
    commentBusy = true;
    commentError = null;
    notifyListeners();
    try {
      final result = await request();
      if (_alive) {
        snapshot = snapshot.copy(comments: result.comments);
        commentsLoadError = null;
      }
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
