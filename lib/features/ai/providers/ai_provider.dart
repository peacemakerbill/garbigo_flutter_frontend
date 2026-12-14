import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/features/ai/data/ai_repository.dart';
import 'package:garbigo_frontend/features/ai/data/ai_studio_repository.dart';
import 'package:garbigo_frontend/features/ai/models/ai_models.dart';
import 'package:garbigo_frontend/features/ai/models/ai_studio_models.dart';
import 'package:garbigo_frontend/features/messenger/messenger_state.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';

class AiState {
  const AiState({
    this.status,
    this.statusLoading = true,
    this.statusError,
    this.conversationId,
    this.title,
    this.messages = const [],
    this.sending = false,
    this.chats = const [],
    this.chatsLoading = false,
    this.liveText = '',
    this.liveTool,
  });

  final AiStatus? status;
  final bool statusLoading;
  final String? statusError;
  final String? conversationId;
  final String? title;
  final List<AiMessage> messages;

  /// True while the assistant is working on an answer, so the screen shows the thinking dots.
  final bool sending;
  final List<AiChatSummary> chats;
  final bool chatsLoading;

  /// The words of the answer so far while it is still being written, and the step the assistant is on.
  final String liveText;
  final String? liveTool;

  bool get ready => status?.ready ?? false;

  AiState copyWith({
    AiStatus? status,
    bool? statusLoading,
    String? statusError,
    bool clearStatusError = false,
    String? conversationId,
    bool clearConversation = false,
    String? title,
    List<AiMessage>? messages,
    bool? sending,
    List<AiChatSummary>? chats,
    bool? chatsLoading,
    String? liveText,
    String? liveTool,
    bool clearLive = false,
    bool clearLiveTool = false,
  }) {
    return AiState(
      status: status ?? this.status,
      statusLoading: statusLoading ?? this.statusLoading,
      statusError: clearStatusError ? null : (statusError ?? this.statusError),
      conversationId: clearConversation ? null : (conversationId ?? this.conversationId),
      title: clearConversation ? null : (title ?? this.title),
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      chats: chats ?? this.chats,
      chatsLoading: chatsLoading ?? this.chatsLoading,
      liveText: clearLive ? '' : (liveText ?? this.liveText),
      liveTool: (clearLive || clearLiveTool) ? null : (liveTool ?? this.liveTool),
    );
  }
}

class AiNotifier extends StateNotifier<AiState> {
  AiNotifier(this._ref) : super(const AiState()) {
    loadStatus();
  }

  final Ref _ref;
  int _next = 0;

  AiRepository get _repo => _ref.read(aiRepositoryProvider);

  String _id() => 'm${_next++}';

  Future<void> loadStatus() async {
    state = state.copyWith(statusLoading: true, clearStatusError: true);
    try {
      final status = await _repo.status();
      state = state.copyWith(status: status, statusLoading: false);
    } catch (e) {
      state = state.copyWith(statusLoading: false, statusError: describeServiceError(e));
    }
  }

  /// Sends what the person typed and adds the answer to the chat.
  Future<void> send(String text) async {
    final message = text.trim();
    if (message.isEmpty || state.sending) return;
    state = state.copyWith(
      messages: [
        ...state.messages,
        AiMessage(id: _id(), sender: AiSender.user, text: message, at: DateTime.now()),
      ],
      sending: true,
      clearLive: true,
    );
    try {
      final reply = await _turn(
        () => _repo.chatStream(conversationId: state.conversationId, message: message),
        () => _repo.chat(conversationId: state.conversationId, message: message),
      );
      _takeReply(reply);
    } catch (e) {
      state = state.copyWith(
        sending: false,
        messages: [
          ...state.messages,
          AiMessage(
            id: _id(),
            sender: AiSender.assistant,
            text: aiProblem(e),
            at: DateTime.now(),
            isError: true,
            retryText: message,
          ),
        ],
      );
    }
  }

  /// Runs a waiting change after the person pressed Confirm.
  Future<void> confirm(String messageId, {required bool acknowledged}) =>
      _decide(messageId, approve: true, acknowledged: acknowledged);

  Future<void> cancel(String messageId) => _decide(messageId, approve: false, acknowledged: false);

  Future<void> _decide(String messageId, {required bool approve, required bool acknowledged}) async {
    final index = state.messages.indexWhere((m) => m.id == messageId);
    if (index < 0) return;
    final pending = state.messages[index].pending;
    if (pending == null) return;
    _setPendingState(messageId, AiPendingState.working);
    state = state.copyWith(sending: true);
    try {
      final reply = approve
          ? await _turn(
              () => _repo.confirmStream(pending.id, acknowledged: acknowledged),
              () => _repo.confirm(pending.id, acknowledged: acknowledged),
            )
          : await _turn(() => _repo.cancelStream(pending.id), () => _repo.cancel(pending.id));
      final ok = reply.action?.ok ?? false;
      _setPendingState(
        messageId,
        approve ? (ok ? AiPendingState.done : AiPendingState.failed) : AiPendingState.cancelled,
      );
      _takeReply(reply);
      if (approve && ok) _refreshRelated();
    } catch (e) {
      final text = aiProblem(e);
      final gone = text.toLowerCase().contains('expired');
      _setPendingState(messageId, gone ? AiPendingState.expired : AiPendingState.open);
      state = state.copyWith(
        sending: false,
        messages: [
          ...state.messages,
          AiMessage(id: _id(), sender: AiSender.assistant, text: text, at: DateTime.now(), isError: true),
        ],
      );
    }
  }

  /// Reads one streamed turn into a reply, showing the words as they come. When the service has no streaming route (an
  /// older service) it quietly uses the plain call instead.
  Future<AiReply> _turn(Stream<AiStreamEvent> Function() streamed, Future<AiReply> Function() plain) async {
    var started = false;
    var fresh = true;
    try {
      AiReply? reply;
      await for (final event in streamed()) {
        started = true;
        switch (event.type) {
          case 'delta':
            final more = (event.data['t'] ?? '').toString();
            state = state.copyWith(liveText: fresh ? more : state.liveText + more, clearLiveTool: true);
            fresh = false;
          case 'reset':
            // What was written so far led into tool calls. The next words replace it.
            fresh = true;
          case 'tool':
            state = state.copyWith(liveTool: (event.data['label'] ?? '').toString());
          case 'done':
            reply = AiReply.fromJson(event.data);
          case 'error':
            throw AiFailure((event.data['message'] ?? 'Something went wrong. Please try again.').toString());
        }
      }
      if (reply == null) {
        throw const AiFailure(
          'The connection dropped before the answer was finished. Open this chat again from the history to see whether it was saved.',
        );
      }
      return reply;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (!started && (status == 404 || status == 405 || status == 415 || status == 501)) return plain();
      rethrow;
    } finally {
      state = state.copyWith(clearLive: true);
    }
  }

  void _setPendingState(String messageId, AiPendingState value) {
    state = state.copyWith(
      messages: [
        for (final m in state.messages) m.id == messageId ? m.withPendingState(value) : m,
      ],
    );
  }

  void _takeReply(AiReply reply) {
    state = state.copyWith(
      sending: false,
      conversationId: reply.conversationId.isEmpty ? state.conversationId : reply.conversationId,
      title: reply.title.isEmpty ? state.title : reply.title,
      messages: [
        ...state.messages,
        AiMessage(
          id: _id(),
          sender: AiSender.assistant,
          text: reply.reply,
          at: DateTime.now(),
          steps: reply.steps,
          screens: reply.screens,
          pending: reply.pending,
          documents: reply.documents,
        ),
      ],
    );
  }

  /// Something changed in the wallet or the chats, so the screens that show them load again.
  void _refreshRelated() {
    _ref.invalidate(walletProvider);
    _ref.invalidate(chatsProvider);
  }

  void newChat() {
    state = state.copyWith(clearConversation: true, messages: const [], sending: false);
  }

  Future<void> loadChats() async {
    state = state.copyWith(chatsLoading: true);
    try {
      final chats = await _repo.conversations();
      state = state.copyWith(chats: chats, chatsLoading: false);
    } catch (_) {
      state = state.copyWith(chatsLoading: false);
    }
  }

  Future<void> openChat(String id) async {
    state = state.copyWith(sending: true);
    try {
      final transcript = await _repo.conversation(id);
      final messages = [...transcript.messages];
      if (transcript.pending != null) {
        messages.add(AiMessage(
          id: _id(),
          sender: AiSender.assistant,
          text: 'This is still waiting for you.',
          at: DateTime.now(),
          pending: transcript.pending,
        ));
      }
      state = state.copyWith(
        conversationId: transcript.id,
        title: transcript.title,
        messages: messages,
        sending: false,
      );
    } catch (e) {
      state = state.copyWith(
        sending: false,
        messages: [
          ...state.messages,
          AiMessage(id: _id(), sender: AiSender.assistant, text: describeServiceError(e), at: DateTime.now(), isError: true),
        ],
      );
    }
  }

  Future<void> deleteChat(String id) async {
    try {
      await _repo.deleteConversation(id);
    } catch (_) {
      return;
    }
    if (state.conversationId == id) newChat();
    await loadChats();
  }

  Future<void> deleteAllChats() async {
    try {
      await _repo.deleteAll();
    } catch (_) {
      return;
    }
    newChat();
    state = state.copyWith(chats: const []);
  }
}

final aiProvider = StateNotifierProvider<AiNotifier, AiState>((ref) => AiNotifier(ref));
