import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/widgets/virtualized_tool_output.dart';

void main() {
  test('linesOf bounds long outputs by lines and chars', () {
    final long = List.generate(1000, (i) => 'line $i').join('\n');
    final lines = VirtualizedToolOutput.linesOf(long, maxLines: 50);
    expect(lines, hasLength(51));
    expect(lines.first, 'line 0');
    expect(lines.last, contains('950 lines hidden'));

    final huge = 'x' * 100000;
    expect(VirtualizedToolOutput.linesOf(huge, maxChars: 100).single, hasLength(100));
  });
}
