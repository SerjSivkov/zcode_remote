import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/widgets/chat_composer.dart';

void main() {
  test('mobile viewport always skips automatic composer focus', () {
    expect(
      resolveComposerFocusPolicy(
        autoFocusEnabled: true,
        disabled: false,
        isMobileViewport: true,
      ),
      ComposerFocusPolicy.skip,
    );
  });

  test('desktop viewport defers when disabled and focuses otherwise', () {
    expect(
      resolveComposerFocusPolicy(
        autoFocusEnabled: true,
        disabled: true,
        isMobileViewport: false,
      ),
      ComposerFocusPolicy.defer,
    );
    expect(
      resolveComposerFocusPolicy(
        autoFocusEnabled: true,
        disabled: false,
        isMobileViewport: false,
      ),
      ComposerFocusPolicy.focusNow,
    );
    expect(
      resolveComposerFocusPolicy(
        autoFocusEnabled: false,
        disabled: false,
        isMobileViewport: false,
      ),
      ComposerFocusPolicy.skip,
    );
  });
  test('compact chat header applies to 320-360px screens', () {
    expect(isCompactChatHeader(320), isTrue);
    expect(isCompactChatHeader(360), isTrue);
    expect(isCompactChatHeader(400), isFalse);
    expect(isCompactChatHeader(768), isFalse);
  });

}
