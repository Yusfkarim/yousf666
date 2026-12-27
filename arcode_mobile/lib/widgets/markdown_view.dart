import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../markdown.dart';
import '../theme.dart';

/// Renders model replies with the app's Markdown subset.
class MarkdownView extends StatelessWidget {
  const MarkdownView(this.source, {super.key, this.selectable = false});

  final String source;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    final List<MdBlock> blocks = parseMarkdown(source);
    if (blocks.isEmpty) {
      return Text(
        source,
        style: TextStyle(color: palette.text, fontSize: 15, height: 1.55),
      );
    }
    final TextStyle body = TextStyle(
      color: palette.text,
      fontSize: 15,
      height: 1.6,
    );
    final List<Widget> children = <Widget>[];
    for (final MdBlock block in blocks) {
      children.add(_block(context, block, body));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  Widget _block(BuildContext context, MdBlock block, TextStyle body) {
    final ArcodePalette palette = context.palette;
    switch (block.type) {
      case MdBlockType.code:
        return _CodeBlock(code: block.text, language: block.lang);
      case MdBlockType.heading:
        final double size = switch (block.level) {
          1 => 21,
          2 => 19,
          3 => 17,
          _ => 16,
        };
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            block.text,
            style: body.copyWith(
              fontSize: size,
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
        );
      case MdBlockType.quote:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: BorderDirectional(
              start: BorderSide(color: palette.accent, width: 3),
            ),
          ),
          child: _text(context, block.text, body.copyWith(color: palette.textWeak)),
        );
      case MdBlockType.bullets:
      case MdBlockType.ordered:
        final List<Widget> items = <Widget>[];
        for (int i = 0; i < block.items.length; i += 1) {
          final String marker =
              block.type == MdBlockType.ordered ? '${i + 1}.' : '•';
          items.add(Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 22,
                  child: Text(marker, style: body.copyWith(color: palette.textWeak)),
                ),
                Expanded(child: _text(context, block.items[i], body)),
              ],
            ),
          ));
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: items,
          ),
        );
      case MdBlockType.paragraph:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _text(context, block.text, body),
        );
    }
  }

  Widget _text(BuildContext context, String text, TextStyle style) {
    final ArcodePalette palette = context.palette;
    final TextSpan span = TextSpan(
      children: inlineSpans(
        text,
        style,
        codeColor: palette.accent,
        codeBackground: palette.surfaceAlt,
      ),
    );
    if (selectable) {
      return SelectableText.rich(span, textAlign: TextAlign.start);
    }
    return Text.rich(span, textAlign: TextAlign.start);
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, this.language});

  final String code;
  final String? language;

  @override
  Widget build(BuildContext context) {
    final ArcodePalette palette = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: palette.codeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 4, top: 2),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    (language ?? 'code').toUpperCase(),
                    style: TextStyle(
                      color: palette.textWeak,
                      fontSize: 11,
                      letterSpacing: 0.6,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Copy',
                  iconSize: 16,
                  color: palette.textWeak,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (!context.mounted) return;
                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                      SnackBar(
                        content: Text(
                          '✓',
                          style: TextStyle(color: palette.text),
                        ),
                        duration: const Duration(milliseconds: 900),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Text(
              code,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                height: 1.5,
                color: palette.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
