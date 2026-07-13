import 'dart:async';

import 'relay_client.dart';
import 'rpc_bridge.dart';
import 'rpc_dictionary.dart';
import 'workspace_composer_session.dart';

typedef WorkspaceRpcCall = Future<Object?> Function(
  String channel,
  String method, [
  Object? arg,
]);

/// A custom (or preset) model provider as returned by `model-provider.getAll`.
class ModelProviderInfo {
  const ModelProviderInfo({
    required this.id,
    required this.name,
    required this.modelIds,
  });

  final String id;
  final String name;
  final List<String> modelIds;
}

/// User-selected model for [TaskFactory.createAndOptionallyPrompt].
///
/// Wire format matches web `xp(providerId, modelName)` →
/// `custom:<providerId>:<modelName>` (also accepted as `providerId/modelId`).
class ModelSelection {
  const ModelSelection({
    required this.providerId,
    required this.providerName,
    required this.modelId,
  });

  final String providerId;
  final String providerName;
  final String modelId;

  /// Value passed as `createTask.model` (web custom model value).
  String get wireValue => 'custom:$providerId:$modelId';

  /// Slash form used by web `zx` / `Bx` parser.
  String get slashValue => '$providerId/$modelId';

  /// Display label (full model id); UI may truncate.
  String get label => modelId;

  static ModelSelection? tryParse(
    String? raw, {
    List<ModelProviderInfo> providers = const [],
  }) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return null;

    String? providerId;
    String? modelId;

    if (value.startsWith('custom:')) {
      final rest = value.substring('custom:'.length);
      final colon = rest.indexOf(':');
      if (colon > 0 && colon < rest.length - 1) {
        providerId = rest.substring(0, colon).trim();
        modelId = rest.substring(colon + 1).trim();
      } else if (rest.isNotEmpty) {
        // Supplier key only: `custom:<providerId>`.
        providerId = rest.trim();
      }
    } else {
      final slash = value.indexOf('/');
      if (slash > 0 && slash < value.length - 1) {
        providerId = value.substring(0, slash).trim();
        modelId = value.substring(slash + 1).trim();
      } else {
        modelId = value;
      }
    }

    ModelProviderInfo? provider;
    if (providerId != null && providerId.isNotEmpty) {
      for (final p in providers) {
        if (p.id == providerId) {
          provider = p;
          break;
        }
      }
    } else if (modelId != null) {
      for (final p in providers) {
        if (p.modelIds.any((m) => m.toLowerCase() == modelId!.toLowerCase())) {
          provider = p;
          providerId = p.id;
          break;
        }
      }
      provider ??= providers.isNotEmpty ? providers.first : null;
      providerId ??= provider?.id;
    }

    if (providerId == null || providerId.isEmpty) return null;

    if (modelId == null || modelId.isEmpty) {
      if (provider == null || provider.modelIds.isEmpty) return null;
      modelId = provider.modelIds.first;
    }

    return ModelSelection(
      providerId: providerId,
      providerName: provider?.name ?? providerId,
      modelId: modelId,
    );
  }
}

/// Result of loading composer model/mode/thought defaults from the desktop.
class ComposerSettingsSnapshot {
  const ComposerSettingsSnapshot({
    required this.providers,
    this.selectedModel,
    this.mode,
    this.thoughtLevel,
    this.loadError,
  });

  final List<ModelProviderInfo> providers;
  final ModelSelection? selectedModel;
  final AgentMode? mode;
  final ThoughtLevel? thoughtLevel;
  final String? loadError;
}

/// Loads model providers + workspace preferred mode/thought over RPC.
class ModelProviderCatalog {
  ModelProviderCatalog(this._relay, {WorkspaceComposerSession? session})
      : _session = session;

  final RelayClient _relay;
  final WorkspaceComposerSession? _session;

  /// Opens one workspace bridge and loads providers + preferred settings.
  Future<ComposerSettingsSnapshot> load({
    required String workspacePath,
    String provider = 'glm',
    Duration initializeTimeout = const Duration(seconds: 20),
  }) async {
    final session = _session;
    if (session != null) {
      await session.ensureReady();
      return _loadWithCall(
        call: session.call,
        workspacePath: workspacePath,
        provider: provider,
      );
    }

    final bridge = _relay.openBridge(workspacePath);
    try {
      await _waitInitialized(bridge, initializeTimeout);
      return _loadWithCall(
        call: bridge.call,
        workspacePath: workspacePath,
        provider: provider,
      );
    } on TimeoutException {
      throw StateError('Timed out waiting for workspace bridge Initialize');
    } finally {
      bridge.dispose();
      _relay.closeBridge(bridge);
    }
  }

  /// Loads providers/settings over an existing workspace bridge (no extra open).
  Future<ComposerSettingsSnapshot> loadUsingCall({
    required WorkspaceRpcCall call,
    required String workspacePath,
    String provider = 'glm',
    bool allowDefaultSelection = true,
  }) =>
      _loadWithCall(
        call: call,
        workspacePath: workspacePath,
        provider: provider,
        allowDefaultSelection: allowDefaultSelection,
      );

  Future<ComposerSettingsSnapshot> _loadWithCall({
    required WorkspaceRpcCall call,
    required String workspacePath,
    required String provider,
    bool allowDefaultSelection = true,
  }) async {
      final errors = <String>[];
      var providers = <ModelProviderInfo>[];

      // Prefer authoritative getAll; cache is often empty on a fresh bridge.
      try {
        providers = parseProviders(
          await call(RpcChannels.modelProvider, 'getAll', null),
        );
      } catch (e) {
        errors.add('getAll: $e');
      }

      if (providers.isEmpty) {
        try {
          providers = parseProviders(
            await call(
              RpcChannels.modelProvider,
              'getAllCached',
              null,
            ),
          );
        } catch (e) {
          errors.add('getAllCached: $e');
        }
      }

      if (providers.isEmpty) {
        try {
          final snap = await call(
            RpcChannels.modelProvider,
            'getProviderRegistrySnapshot',
            null,
          );
          providers = parseProviders(snap);
        } catch (e) {
          errors.add('getProviderRegistrySnapshot: $e');
        }
      }

      providers = providers.where((p) => p.modelIds.isNotEmpty).toList();

      ModelSelection? selected;
      try {
        final resolution = await call(
          RpcChannels.modelProvider,
          'resolveWorkspaceModelSelection',
          {
            'zcodeProvider': provider,
            'workspacePath': workspacePath,
            'modelProviders': [
              for (final p in providers)
                {
                  'id': p.id,
                  'name': p.name,
                  'models': p.modelIds,
                },
            ],
            'providersReady': providers.isNotEmpty,
          },
        );
        selected = _selectionFromResolution(resolution, providers);
      } catch (e) {
        errors.add('resolveWorkspaceModelSelection: $e');
      }

      selected ??= allowDefaultSelection && providers.isNotEmpty
          ? _defaultSelection(providers)
          : null;

      AgentMode? mode;
      ThoughtLevel? thought;
      try {
        final preferredMode = await call(
          RpcChannels.task,
          'getWorkspacePreferredMode',
          {
            'workspacePath': workspacePath,
            'provider': provider,
          },
        );
        mode = _modeFromPreferred(preferredMode);
      } catch (e) {
        errors.add('getWorkspacePreferredMode: $e');
      }

      try {
        final preferredThought = await call(
          RpcChannels.task,
          'getWorkspacePreferredThoughtLevel',
          {
            'workspacePath': workspacePath,
            'provider': provider,
          },
        );
        thought = _thoughtFromPreferred(preferredThought);
      } catch (e) {
        errors.add('getWorkspacePreferredThoughtLevel: $e');
      }

      return ComposerSettingsSnapshot(
        providers: providers,
        selectedModel: selected,
        mode: mode,
        thoughtLevel: thought,
        loadError: providers.isEmpty && errors.isNotEmpty
            ? errors.join('\n')
            : null,
      );
  }

  static Future<void> _waitInitialized(
    RpcBridge bridge,
    Duration timeout,
  ) async {
    if (bridge.isInitialized) return;
    await bridge.onInitialize.first.timeout(timeout);
  }

  static ModelSelection? _defaultSelection(
    List<ModelProviderInfo> providers,
  ) {
    for (final provider in providers) {
      if (provider.modelIds.isEmpty) continue;
      return ModelSelection(
        providerId: provider.id,
        providerName: provider.name,
        modelId: provider.modelIds.first,
      );
    }
    return null;
  }

  static ModelSelection? _selectionFromResolution(
    Object? raw,
    List<ModelProviderInfo> providers,
  ) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final candidates = <String?>[
      map['selectedModel']?.toString(),
      map['model']?.toString(),
      map['modelId']?.toString(),
      map['currentValue']?.toString(),
      if (map['selectedSupplierKey'] != null)
        map['selectedSupplierKey'].toString(),
    ];
    for (final candidate in candidates) {
      final parsed = ModelSelection.tryParse(
        candidate,
        providers: providers,
      );
      if (parsed != null) return parsed;
    }
    return null;
  }

  static AgentMode? _modeFromPreferred(Object? raw) {
    if (raw is Map) {
      final mode = Map<String, dynamic>.from(raw)['mode'];
      if (mode is String && mode.trim().isNotEmpty) {
        return AgentMode.fromId(mode);
      }
    } else if (raw is String && raw.trim().isNotEmpty) {
      return AgentMode.fromId(raw);
    }
    return null;
  }

  static ThoughtLevel? _thoughtFromPreferred(Object? raw) {
    if (raw is Map) {
      final level = Map<String, dynamic>.from(raw)['thoughtLevel'];
      if (level is String && level.trim().isNotEmpty) {
        return ThoughtLevel.fromId(level);
      }
    } else if (raw is String && raw.trim().isNotEmpty) {
      return ThoughtLevel.fromId(raw);
    }
    return null;
  }

  /// Parses IPC payload into provider records (tolerant of shape drift).
  static List<ModelProviderInfo> parseProviders(Object? raw) {
    final list = _asProviderList(raw);
    final out = <ModelProviderInfo>[];
    for (final item in list) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] ?? map['providerId'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final name = (map['name'] ?? map['label'] ?? id).toString().trim();
      final models = _parseModelIds(
        map['models'] ?? map['modelList'] ?? map['availableModels'],
      );
      out.add(ModelProviderInfo(id: id, name: name, modelIds: models));
    }
    return out;
  }

  static List<Object?> _asProviderList(Object? raw) {
    if (raw is List) return List<Object?>.from(raw);
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final nested = map['providers'] ??
          map['items'] ??
          map['data'] ??
          map['modelProviders'] ??
          map['registry'];
      if (nested is List) return List<Object?>.from(nested);
      // Snapshot shape: { revision, providers: [...] } already handled;
      // some builds nest under `snapshot`.
      final snapshot = map['snapshot'];
      if (snapshot is Map) {
        return _asProviderList(snapshot);
      }
    }
    return const [];
  }

  static List<String> _parseModelIds(Object? raw) {
    if (raw is! List) return const [];
    final ids = <String>[];
    final seen = <String>{};
    for (final item in raw) {
      String? id;
      if (item is String) {
        id = item.trim();
      } else if (item is Map) {
        final map = Map<String, dynamic>.from(item);
        id = (map['id'] ??
                map['modelId'] ??
                map['name'] ??
                map['modelName'] ??
                '')
            .toString()
            .trim();
        // modelIdByKind values as fallback.
        if (id.isEmpty) {
          final byKind = map['modelIdByKind'];
          if (byKind is Map && byKind.isNotEmpty) {
            final first = byKind.values
                .map((e) => e?.toString().trim() ?? '')
                .firstWhere((e) => e.isNotEmpty, orElse: () => '');
            if (first.isNotEmpty) id = first;
          }
        }
      }
      if (id == null || id.isEmpty) continue;
      final key = id.toLowerCase();
      if (seen.add(key)) ids.add(id);
    }
    return ids;
  }
}

/// Agent permission mode (web composer "Switch mode").
enum AgentMode {
  build,
  edit,
  plan,
  yolo;

  String get id => name;

  static AgentMode fromId(String? raw) {
    final id = (raw ?? '').trim().toLowerCase();
    for (final mode in AgentMode.values) {
      if (mode.id == id) return mode;
    }
    return AgentMode.yolo;
  }
}

/// Thought / reasoning effort level.
enum ThoughtLevel {
  low,
  medium,
  high,
  xhigh;

  String get id => name;

  /// Fill fraction for the compact level bar (web: 25/50/75/100%).
  double get barFraction => switch (this) {
        ThoughtLevel.low => 0.25,
        ThoughtLevel.medium => 0.5,
        ThoughtLevel.high => 0.75,
        ThoughtLevel.xhigh => 1.0,
      };

  static ThoughtLevel fromId(String? raw) {
    final id = (raw ?? '').trim().toLowerCase();
    for (final level in ThoughtLevel.values) {
      if (level.id == id) return level;
    }
    return ThoughtLevel.medium;
  }
}

/// Middle-ellipsis label like web `clau...-4-8`.
String truncateMiddle(String text, {int maxChars = 10}) {
  final t = text.trim();
  if (t.length <= maxChars) return t;
  if (maxChars < 5) return t.substring(0, maxChars);
  final keep = maxChars - 3;
  final head = (keep / 2).ceil();
  final tail = keep - head;
  return '${t.substring(0, head)}...${t.substring(t.length - tail)}';
}
