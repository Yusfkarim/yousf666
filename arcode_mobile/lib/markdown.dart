import 'package:flutter/material.dart';

enum MdBlockType { paragraph, heading, code, bullets, ordered, quote }

class MdBlock {
  const MdBlock({
    required this.type,
    this.text = '',
    this.lang,
    this.level = 0,
    this.items = const <String>[],
  });

  final MdBlockType type;
  final String text;
  final String? lang;
  final int level;
  final List<String> items;
}

final RegExp _fence = RegExp(r'^```');
final RegExp _heading = RegExp(r'^(#{1,6})\s+(.*)$');
final RegExp _bullet = RegExp(r'^[-*+]\s+');
final RegExp _ordered = RegExp(r'^\d+[.)]\s+');

/// Minimal, dependency-free Markdown parser used by the chat view.
///
/// It intentionally understands only the constructs a model reply actually
/// uses: fenced code, headings, lists, quotes and paragraphs. Everything else
/// stays literal text, which keeps the renderer predictable.
List<MdBlock> parseMarkdown(String source) {
  final List<MdBlock> blocks = <MdBlock>[];
  final List<String> lines = source.replaceAll('\r\n', '\n').split('\n');
  final StringBuffer paragraph = StringBuffer();
  int index = 0;

  void flushParagraph() {
    final String text = paragraph.toString().trim();
    if (text.isNotEmpty) {
      blocks.add(MdBlock(type: MdBlockType.paragraph, text: text));
    }
    paragraph.clear();
  }

  while (index < lines.length) {
    final String line = lines[index];
    final String trimmed = line.trim();

    if (_fence.hasMatch(trimmed)) {
      flushParagraph();
      final String language = trimmed.substring(3).trim();
      final StringBuffer code = StringBuffer();
      index += 1;
      while (index < lines.length && !_fence.hasMatch(lines[index].trim())) {
        code.writeln(lines[index]);
        index += 1;
      }
      index += 1; // closing fence
      String body = code.toString();
      if (body.endsWith('\n')) {
        body = body.substring(0, body.length - 1);
      }
      blocks.add(MdBlock(
        type: MdBlockType.code,
        text: body,
        lang: language.isEmpty ? null : language,
      ));
      continue;
    }

    if (trimmed.isEmpty) {
      flushParagraph();
      index += 1;
      continue;
    }

    final RegExpMatch? heading = _heading.firstMatch(trimmed);
    if (heading != null) {
      flushParagraph();
      blocks.add(MdBlock(
        type: MdBlockType.heading,
        text: (heading.group(2) ?? '').trim(),
        level: (heading.group(1) ?? '#').length,
      ));
      index += 1;
      continue;
    }

    if (trimmed.startsWith('>')) {
      flushParagraph();
      final List<String> quoted = <String>[];
      while (index < lines.length && lines[index].trim().startsWith('>')) {
        quoted.add(lines[index].trim().replaceFirst(RegExp(r'^>\s?'), ''));
        index += 1;
      }
      blocks.add(MdBlock(type: MdBlockType.quote, text: quoted.join('\n')));
      continue;
    }

    if (_bullet.hasMatch(trimmed) || _ordered.hasMatch(trimmed)) {
      flushParagraph();
      final bool ordered = _ordered.hasMatch(trimmed);
      final List<String> items = <String>[];
      while (index < lines.length) {
        final String current = lines[index].trim();
        if (ordered && _ordered.hasMatch(current)) {
          items.add(current.replaceFirst(_ordered, ''));
          index += 1;
        } else if (!ordered && _bullet.hasMatch(current)) {
          items.add(current.replaceFirst(_bullet, ''));
          index += 1;
        } else {
          break;
        }
      }
      blocks.add(MdBlock(
        type: ordered ? MdBlockType.ordered : MdBlockType.bullets,
        items: items,
      ));
      continue;
    }

    if (paragraph.isNotEmpty) paragraph.write('\n');
    paragraph.write(trimmed);
    index += 1;
  }

  flushParagraph();
  return blocks;
}

final RegExp _inline = RegExp(r'(\*\*[^*\n]+\*\*|\*[^*\n]+\*|`[^`\n]+`|__[^_\n]+__|_[^_\n]+_)');

/// Formats **bold**, *italic* and `code` runs into spans.
List<InlineSpan> inlineSpans(
  String text,
  TextStyle base, {
  Color? codeColor,
  Color? codeBackground,
}) {
  final List<InlineSpan> spans = <InlineSpan>[];
  int cursor = 0;
  for (final RegExpMatch match in _inline.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start), style: base));
    }
    final String token = match.group(0) ?? '';
    if (token.startsWith('**') && token.length > 4) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: base.copyWith(fontWeight: FontWeight.w700),
      ));
    } else if (token.startsWith('__') && token.length > 4) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: base.copyWith(fontWeight: FontWeight.w700),
      ));
    } else if (token.startsWith('`') && token.length > 2) {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: base.copyWith(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 15) - 0.5,
          color: codeColor ?? base.color,
          backgroundColor: codeBackground ?? Colors.transparent,
        ),
      ));
    } else if (token.length > 2) {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: base.copyWith(fontStyle: FontStyle.italic),
      ));
    } else {
      spans.add(TextSpan(text: token, style: base));
    }
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: base));
  }
  return spans;
}
