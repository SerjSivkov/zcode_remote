/// The zcode remote-control channel/method dictionary.
///
/// Reconstructed from the web client's minified bundle (`usageStatsUiParts`
/// chunk: the `kg` channel enum) and the session subscription handler in
/// `index.js`. These are the string names sent over the VS Code IPC channel
/// that is tunnelled through the relay's `rpc-frame` payloads.
///
/// Usage with [RpcBridge]:
///   bridge.listen(
///     RpcChannels.session,
///     RpcEvents.dynamicSessionEvent,
///     onEvent,
///     SessionSubscription(workspacePath: ..., sessionId: taskId).toArg(),
///   );
library;

/// IPC channel names (`getChannel(<name>)`).
class RpcChannels {
  static const file = 'file';
  static const system = 'system';
  static const terminal = 'terminal';
  static const git = 'git';
  static const gitCheckpoint = 'git-checkpoint';
  static const setting = 'setting';
  static const credential = 'credential';
  static const broadcast = 'broadcast';
  static const task = 'zcode-task';
  static const windowController = 'window-controller';
  static const agent = 'zcode-agent';
  static const session = 'zcode-session';
  static const fileWatcher = 'file-watcher';
  static const oauth = 'oauth';
  static const modelProvider = 'model-provider';
  static const usageStats = 'usage-stats';
  static const codingPlanSubscription = 'coding-plan-subscription';
  static const skills = 'skills';
  static const skillSync = 'skill-sync';
  static const mcpSync = 'mcp-sync';
  static const pluginSync = 'plugin-sync';
  static const plugins = 'plugins';
  static const subagents = 'subagents';
  static const commands = 'commands';
  static const hooks = 'hooks';
  static const memory = 'memory';
  static const outputStyle = 'output-style';
  static const settingsSync = 'settings-sync';
  static const bots = 'bots';
  static const feedback = 'feedback';
  static const conversationShare = 'conversation-share';
  static const repoWiki = 'repo-wiki';
}

/// Event names for `listen(...)`. Names starting with `on`+uppercase are
/// treated as events by the desktop's channel router; `onDynamic*` events
/// take a scope argument and stream continuously.
class RpcEvents {
  /// Streams everything happening in a session/task: agent messages, thoughts,
  /// tool calls, diffs, permission requests, status changes.
  static const dynamicSessionEvent = 'onDynamicSessionEvent';

  /// Streams task-level lifecycle events (status changes, new turns).
  static const dynamicTaskEvent = 'onDynamicTaskEvent';

  /// Streams workspace-level events (task list changes).
  static const dynamicWorkspaceEvent = 'onDynamicWorkspaceEvent';
}

/// Outer event `type` values delivered by [RpcEvents.dynamicSessionEvent].
class SessionEventType {
  static const snapshot = 'snapshot';
  static const sessionEvent = 'session.event';
  static const stateUpdated = 'state.updated';
  static const permissionRequest = 'permission.request';
  static const userInputRequest = 'userInput.request';
  static const userInputResponse = 'userInput.response';
  static const providerRuntimeHeadersRequest =
      'providerRuntimeHeaders.request';
}

/// Inner `session.event.type` values (the raw agent stream).
class AgentEventType {
  static const turnStarted = 'turn.started';
  static const text = 'text';
  static const reasoning = 'reasoning';
  static const tool = 'tool';
  static const compaction = 'compaction';
}

/// Normalised projection types emitted to the UI after processing the raw
/// stream. These are the messages a native task screen renders.
class ProjectedType {
  static const taskRunStarted = 'task_run_started';
  static const goalIterationStarted = 'goal_iteration_started';
  static const agentMessageChunk = 'agent_message_chunk';
  static const thought = 'thought';
  static const content = 'content';
  static const toolCallUpdate = 'tool_call_update';
  static const modeUpdate = 'mode_update';
  static const sessionInfoUpdate = 'session_info_update';
  static const permissionRequest = 'permission_request';
  static const elicitationRequest = 'elicitation_request';
  static const elicitationResponse = 'elicitation_response';
  static const turnSteerQueued = 'turn_steer_queued';
  static const turnSteerStatus = 'turn_steer_status';
  static const glmAgentModelStateUpdate = 'glm_agent_model_state_update';
  static const taskComplete = 'task_complete';
  static const taskError = 'task_error';
}

/// Argument for subscribing to a session's event stream.
///
/// Mirrors the web client's `onDynamicSessionEvent({...})` argument.
/// Verified live: this subscription yields a `snapshot` event followed by
/// continuous `session.event`s (agent text/reasoning/tool/turn updates).
class SessionSubscription {
  const SessionSubscription({
    required this.workspacePath,
    required this.sessionId,
    this.workspaceIdentity,
    this.includeSnapshot = true,
    this.deliveryKind = 'desktop-continuous',
  });

  /// Absolute workspace path (from `workspace-list` task.workspacePath).
  final String workspacePath;

  /// The task/session id (from `workspace-list` task.taskId).
  final String sessionId;

  final String? workspaceIdentity;
  final bool includeSnapshot;
  final String deliveryKind;

  Map<String, dynamic> toArg() => {
        'workspacePath': workspacePath,
        if (workspaceIdentity != null && workspaceIdentity!.trim().isNotEmpty)
          'workspaceIdentity': workspaceIdentity,
        'sessionId': sessionId,
        'deliveryKind': deliveryKind,
        'includeSnapshot': includeSnapshot,
      };
}
