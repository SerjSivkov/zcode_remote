import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/model_provider_catalog.dart';

void main() {
  group('ModelProviderCatalog.parseProviders', () {
    test('parses list of providers with string and object models', () {
      final providers = ModelProviderCatalog.parseProviders([
        {
          'id': 'af3dfa5d-eb52-44a5-b3fd-d54662a211e4',
          'name': 'vibecode',
          'models': [
            'claude-opus-4-8',
            {'id': 'claude-sonnet-4'},
            {'modelId': 'glm-5'},
          ],
        },
        {
          'id': 'empty',
          'name': 'Empty',
          'models': [],
        },
      ]);

      expect(providers, hasLength(2));
      expect(providers.first.name, 'vibecode');
      expect(providers.first.modelIds, [
        'claude-opus-4-8',
        'claude-sonnet-4',
        'glm-5',
      ]);
      expect(providers.last.modelIds, isEmpty);
    });

    test('parses nested providers / snapshot keys', () {
      final providers = ModelProviderCatalog.parseProviders({
        'snapshot': {
          'providers': [
            {'id': 'p1', 'name': 'One', 'models': ['m1']},
          ],
        },
      });
      expect(providers, hasLength(1));
      expect(providers.single.id, 'p1');
      expect(providers.single.modelIds, ['m1']);
    });
  });

  group('ModelSelection', () {
    test('wireValue matches web custom model value', () {
      const selection = ModelSelection(
        providerId: 'af3dfa5d-eb52-44a5-b3fd-d54662a211e4',
        providerName: 'vibecode',
        modelId: 'claude-opus-4-8',
      );
      expect(
        selection.wireValue,
        'custom:af3dfa5d-eb52-44a5-b3fd-d54662a211e4:claude-opus-4-8',
      );
    });

    test('tryParse custom and slash formats', () {
      final providers = [
        const ModelProviderInfo(
          id: 'af3dfa5d-eb52-44a5-b3fd-d54662a211e4',
          name: 'vibecode',
          modelIds: ['claude-opus-4-8', 'claude-sonnet-4'],
        ),
      ];
      final custom = ModelSelection.tryParse(
        'custom:af3dfa5d-eb52-44a5-b3fd-d54662a211e4:claude-opus-4-8',
        providers: providers,
      );
      expect(custom?.modelId, 'claude-opus-4-8');
      expect(custom?.providerName, 'vibecode');

      final slash = ModelSelection.tryParse(
        'af3dfa5d-eb52-44a5-b3fd-d54662a211e4/claude-sonnet-4',
        providers: providers,
      );
      expect(slash?.modelId, 'claude-sonnet-4');
    });
  });

  group('truncateMiddle', () {
    test('keeps short strings', () {
      expect(truncateMiddle('short'), 'short');
    });

    test('ellipsizes long model ids', () {
      expect(truncateMiddle('claude-opus-4-8', maxChars: 11), 'clau...-4-8');
    });
  });

  group('enums', () {
    test('AgentMode and ThoughtLevel parse ids', () {
      expect(AgentMode.fromId('plan'), AgentMode.plan);
      expect(AgentMode.fromId('nope'), AgentMode.yolo);
      expect(ThoughtLevel.fromId('xhigh'), ThoughtLevel.xhigh);
      expect(ThoughtLevel.fromId(null), ThoughtLevel.medium);
      expect(ThoughtLevel.medium.barFraction, 0.5);
    });
  });
}
