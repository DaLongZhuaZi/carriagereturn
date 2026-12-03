import { describe, beforeEach, it, expect } from '@ohos/hypium';
import { DocModel, emptyDoc } from '../main/ets/model/DocModelCore';
import { DocData, MachineKind, RibbonKind } from '../main/ets/model/DocModel';
import { photoFileName, randomHex4 } from '../main/ets/model/PhotoNaming';
import {
  VIEWER_PARTS, VIEWER_MODELS, modelForKind, modelKinds, presetDist, partMetricAt,
  presetCount, presetAt, presetLabelKey,
  partCount, partByNode, partIndexOfNode,
  defaultRig, rigApplyPreset, rigOrbit, rigPitch, rigZoom, rigReset,
  DEFAULT_ELEV, DEFAULT_YAW, MAX_ELEV, ZOOM_SENSITIVITY,
  explodeAmount, partExplodeOffset, nodeExplodeOffset,
  partFocus, HIGHLIGHT_RADIUS_FACTOR, HIGHLIGHT_MIN_MODEL_FACTOR,
  HIGHLIGHT_PULSE_SCALE, HIGHLIGHT_PULSE_MS,
  defaultInteraction, interactionSetExplode, interactionSelectPart,
  interactionClearPick, interactionReset,
} from '../main/ets/model/ViewerCore';

/**
 * 回车 · 文档模型内核单测（本地单测，无需真机）
 *
 * 只测纯逻辑：落字、退格、跨行合并、换行、行末预告铃、纯文本视图、标题。
 * 存储 I/O（DocStore）依赖沙箱，放 ohosTest 真机测；本文件不 import 任何 @kit。
 */
export default function localUnitTest() {
  describe('DocModelCore', () => {
    let doc: DocModel = new DocModel();

    beforeEach(() => {
      doc = new DocModel();
    });

    it('empty_doc_has_one_blank_line', 0, () => {
      const d: DocModel = new DocModel();
      expect(d.getLines().length).assertEqual(1);
      expect(d.getLines()[0].text).assertEqual('');
      expect(d.getCursor().line).assertEqual(0);
      expect(d.getCursor().offset).assertEqual(0);
      expect(d.isEmpty()).assertTrue();
    });

    it('insert_char_advances_cursor', 0, () => {
      const out = doc.insertText('a', 40);
      expect(out.changed).assertTrue();
      expect(out.lineBreak).assertFalse();
      expect(doc.getLines()[0].text).assertEqual('a');
      expect(doc.getCursor().offset).assertEqual(1);
    });

    it('insert_multiple_chars_keeps_order', 0, () => {
      doc.insertText('a', 40);
      doc.insertText('b', 40);
      doc.insertText('c', 40);
      expect(doc.getLines()[0].text).assertEqual('abc');
      expect(doc.getCursor().offset).assertEqual(3);
      expect(doc.charCount()).assertEqual(3);
    });

    it('insert_at_middle_splices_text', 0, () => {
      doc.insertText('a', 40);
      doc.insertText('c', 40);
      doc.setCursor({ line: 0, offset: 1 });
      doc.insertText('b', 40);
      expect(doc.getLines()[0].text).assertEqual('abc');
      expect(doc.getCursor().offset).assertEqual(2);
    });

    it('empty_string_is_noop', 0, () => {
      const out = doc.insertText('', 40);
      expect(out.changed).assertFalse();
      expect(doc.getLines()[0].text).assertEqual('');
    });

    it('backspace_deletes_left_char', 0, () => {
      doc.insertText('a', 40);
      doc.insertText('b', 40);
      const out = doc.backspace();
      expect(out.changed).assertTrue();
      expect(doc.getLines()[0].text).assertEqual('a');
      expect(doc.getCursor().offset).assertEqual(1);
    });

    it('backspace_at_doc_start_is_noop', 0, () => {
      const out = doc.backspace();
      expect(out.changed).assertFalse();
      expect(doc.getLines().length).assertEqual(1);
      expect(doc.getCursor().offset).assertEqual(0);
    });

    it('backspace_at_line_start_merges_previous_line', 0, () => {
      doc.insertText('a', 40);
      doc.newline();
      doc.insertText('b', 40);
      expect(doc.getLines().length).assertEqual(2);
      expect(doc.getCursor().line).assertEqual(1);
      expect(doc.getCursor().offset).assertEqual(1);

      // 光标移到第二行行首，退格应把 "b" 并入第一行
      doc.setCursor({ line: 1, offset: 0 });
      const out = doc.backspace();
      expect(out.changed).assertTrue();
      expect(doc.getLines().length).assertEqual(1);
      expect(doc.getLines()[0].text).assertEqual('ab');
      expect(doc.getCursor().line).assertEqual(0);
      expect(doc.getCursor().offset).assertEqual(1);
    });

    it('newline_splits_at_cursor', 0, () => {
      doc.insertText('a', 40);
      doc.insertText('b', 40);
      doc.setCursor({ line: 0, offset: 1 });
      const out = doc.newline();
      expect(out.changed).assertTrue();
      expect(out.lineBreak).assertTrue();
      expect(doc.getLines().length).assertEqual(2);
      expect(doc.getLines()[0].text).assertEqual('a');
      expect(doc.getLines()[1].text).assertEqual('b');
      expect(doc.getCursor().line).assertEqual(1);
      expect(doc.getCursor().offset).assertEqual(0);
    });

    it('newline_carries_current_ribbon', 0, () => {
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('a', 40);
      doc.newline();
      expect(doc.getLines()[1].ribbon).assertEqual(RibbonKind.RED);
    });

    it('margin_bell_rings_once_near_line_end', 0, () => {
      // charsPerLine = 20：第 12 个字落完后 remaining = 8，应响铃且只响一次
      let rang: number = 0;
      for (let i = 0; i < 15; i++) {
        const out = doc.insertText('x', 20);
        if (out.marginBell) {
          rang += 1;
        }
      }
      expect(rang).assertEqual(1);
    });

    it('margin_bell_does_not_ring_when_far_from_end', 0, () => {
      const out = doc.insertText('x', 80);
      expect(out.marginBell).assertFalse();
    });

    it('plain_text_joins_lines_with_newline', 0, () => {
      doc.insertText('a', 40);
      doc.newline();
      doc.insertText('b', 40);
      expect(doc.toPlainText()).assertEqual('a\nb\n');
    });

    it('chinese_chars_count_one_each', 0, () => {
      doc.insertText('中', 40);
      doc.insertText('文', 40);
      expect(doc.getLines()[0].text).assertEqual('中文');
      expect(doc.getCursor().offset).assertEqual(2);
      expect(doc.charCount()).assertEqual(2);
    });

    it('title_uses_first_non_empty_line', 0, () => {
      doc.newline();
      doc.insertText('题', 40);
      expect(doc.title('未命名')).assertEqual('题');
    });

    it('title_falls_back_when_empty', 0, () => {
      expect(doc.title('未命名')).assertEqual('未命名');
    });

    it('title_truncates_long_line', 0, () => {
      let s: string = '';
      for (let i = 0; i < 30; i++) {
        s += 'a';
      }
      doc.insertText(s, 80);
      expect(doc.title('x').length).assertEqual(24);
    });

    it('restore_from_doc_data_clamps_cursor', 0, () => {
      const data: DocData = {
        lines: [{ text: 'abc', ribbon: RibbonKind.BLACK }],
        cursor: { line: 5, offset: 99 },
        meta: emptyDoc().meta,
      };
      const restored: DocModel = new DocModel(data);
      expect(restored.getCursor().line).assertEqual(0);
      expect(restored.getCursor().offset).assertEqual(3);
      expect(restored.getLines()[0].text).assertEqual('abc');
    });

    it('restore_empty_lines_falls_back_to_one_line', 0, () => {
      const base = emptyDoc();
      const data: DocData = { lines: [], cursor: { line: 0, offset: 0 }, meta: base.meta };
      const restored: DocModel = new DocModel(data);
      expect(restored.getLines().length).assertEqual(1);
    });

    it('set_machine_and_paper_write_meta', 0, () => {
      doc.setMachine(MachineKind.ELECTRIC_1960S);
      expect(doc.getMeta().machine).assertEqual(MachineKind.ELECTRIC_1960S);
    });

    it('to_doc_data_roundtrip', 0, () => {
      doc.insertText('h', 40);
      doc.insertText('i', 40);
      const data: DocData = doc.toDocData();
      const again: DocModel = new DocModel(data);
      expect(again.getLines()[0].text).assertEqual('hi');
      expect(again.getCursor().offset).assertEqual(2);
    });

    // ---- 照片插入 封面批：封面照片字段与文件名唯一性 ----
    it('set_cover_photo_writes_meta', 0, () => {
      doc.setCoverPhoto('/data/storage/el2/base/files/imports/photo/1-abcd-cat.jpg');
      expect(doc.toDocData().meta.coverPhoto)
        .assertEqual('/data/storage/el2/base/files/imports/photo/1-abcd-cat.jpg');
    });

    it('set_cover_photo_updates_updated_at', 0, () => {
      doc.getMeta().updatedAt = 1;
      doc.setCoverPhoto('/x.jpg');
      expect(doc.getMeta().updatedAt > 1).assertTrue();
    });

    it('clear_cover_photo_empties_meta', 0, () => {
      doc.setCoverPhoto('/x.jpg');
      doc.clearCoverPhoto();
      expect(doc.toDocData().meta.coverPhoto === undefined).assertTrue();
    });

    it('clear_cover_photo_updates_updated_at', 0, () => {
      doc.setCoverPhoto('/x.jpg');
      doc.getMeta().updatedAt = 1;
      doc.clearCoverPhoto();
      expect(doc.getMeta().updatedAt > 1).assertTrue();
    });

    it('old_doc_without_cover_photo_is_treated_as_none', 0, () => {
      // 模拟老文档 JSON：meta 里根本没有 coverPhoto 字段
      const base = emptyDoc();
      const data: DocData = {
        lines: [{ text: 'old', ribbon: RibbonKind.BLACK }],
        cursor: { line: 0, offset: 3 },
        meta: base.meta,
      };
      const restored: DocModel = new DocModel(data);
      expect(restored.getMeta().coverPhoto === undefined).assertTrue();
      expect(restored.toDocData().meta.coverPhoto === undefined).assertTrue();
    });

    it('copy_to_sandbox_name_has_timestamp_and_hex', 0, () => {
      const stamp: number = 1733200000000;
      const name: string = photoFileName(stamp, randomHex4(), 'cat.jpg');
      expect(name.startsWith('1733200000000-')).assertTrue();
      expect(name.endsWith('-cat.jpg')).assertTrue();
      // 时间戳 + '-' + 4 位 hex + '-' + 原名
      expect(name.length).assertEqual('1733200000000-'.length + 4 + '-cat.jpg'.length);
    });

    it('random_hex_is_4_chars_and_names_are_unique', 0, () => {
      const seen: Set<string> = new Set<string>();
      for (let i = 0; i < 20; i++) {
        const hex: string = randomHex4();
        expect(hex.length).assertEqual(4);
        seen.add(photoFileName(1733200000000, hex, 'same.jpg'));
      }
      // 同一毫秒、同一原名连续 20 次，目标名必须能区分（随机 hex 碰撞概率极低）
      expect(seen.size > 1).assertTrue();
    });

    // ---- 照片插入 正文批：照片行模型语义 ----

    it('insert_photo_line_adds_photo_row_after_cursor', 0, () => {
      doc.insertText('a', 40);
      doc.newline();
      doc.setCursor({ line: 1, offset: 0 });
      const out = doc.insertPhotoLine('/p1.jpg');
      expect(out.changed).assertTrue();
      expect(out.lineBreak).assertFalse();
      expect(doc.getLines().length).assertEqual(3);
      expect(doc.getLines()[2].photo).assertEqual('/p1.jpg');
      expect(doc.getLines()[2].text).assertEqual('');
      expect(doc.getCursor().line).assertEqual(2);
      expect(doc.getCursor().offset).assertEqual(0);
    });

    it('typing_on_photo_row_creates_text_line_after', 0, () => {
      doc.insertText('a', 40);
      doc.setCursor({ line: 0, offset: 1 });
      doc.insertPhotoLine('/p1.jpg');
      expect(doc.getCursor().line).assertEqual(1);
      const out = doc.insertText('b', 40);
      expect(out.lineBreak).assertTrue();
      expect(doc.getLines().length).assertEqual(3);
      expect(doc.getLines()[1].text).assertEqual('');
      expect(doc.getLines()[1].photo).assertEqual('/p1.jpg');
      expect(doc.getLines()[2].text).assertEqual('b');
      expect(doc.getCursor().line).assertEqual(2);
      expect(doc.getCursor().offset).assertEqual(1);
    });

    it('newline_on_photo_row_inserts_empty_text_line', 0, () => {
      const data: DocData = {
        lines: [
          { text: 'a', ribbon: RibbonKind.BLACK },
          { text: '', ribbon: RibbonKind.BLACK, photo: '/p1.jpg' },
          { text: 'z', ribbon: RibbonKind.BLACK },
        ],
        cursor: { line: 1, offset: 0 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      const out = m.newline();
      expect(out.changed).assertTrue();
      expect(m.getLines().length).assertEqual(4);
      expect(m.getLines()[2].text).assertEqual('');
      expect(m.getLines()[2].photo === undefined).assertTrue();
      expect(m.getCursor().line).assertEqual(2);
      expect(m.getCursor().offset).assertEqual(0);
    });

    it('backspace_on_photo_row_takes_two_steps', 0, () => {
      doc.insertText('a', 40);
      doc.setCursor({ line: 0, offset: 1 });
      doc.insertPhotoLine('/p1.jpg');
      expect(doc.getCursor().line).assertEqual(1);
      // 第一步：只选中，不删行
      const first = doc.backspace();
      expect(first.changed).assertFalse();
      expect(first.photoSelected).assertTrue();
      expect(doc.getSelectedPhotoLine()).assertEqual(1);
      expect(doc.getLines().length).assertEqual(2);
      // 第二步：删行并回填 removedPhoto，光标到上一行行尾
      const second = doc.backspace();
      expect(second.changed).assertTrue();
      expect(second.removedPhoto).assertEqual('/p1.jpg');
      expect(doc.getLines().length).assertEqual(1);
      expect(doc.getCursor().line).assertEqual(0);
      expect(doc.getCursor().offset).assertEqual(1);
      expect(doc.getSelectedPhotoLine()).assertEqual(-1);
    });

    it('backspace_at_text_line_start_selects_previous_photo_row', 0, () => {
      const data: DocData = {
        lines: [
          { text: 'a', ribbon: RibbonKind.BLACK },
          { text: '', ribbon: RibbonKind.BLACK, photo: '/p1.jpg' },
          { text: 'b', ribbon: RibbonKind.BLACK },
        ],
        cursor: { line: 2, offset: 0 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      const first = m.backspace();
      expect(first.photoSelected).assertTrue();
      expect(m.getSelectedPhotoLine()).assertEqual(1);
      expect(m.getCursor().line).assertEqual(1);
      expect(m.getCursor().offset).assertEqual(0);
      const second = m.backspace();
      expect(second.removedPhoto).assertEqual('/p1.jpg');
      expect(m.getLines().length).assertEqual(2);
      // 当前文字行前移一位，光标停在它的行首
      expect(m.getCursor().line).assertEqual(1);
      expect(m.getCursor().offset).assertEqual(0);
    });

    it('plain_text_skips_photo_rows', 0, () => {
      const data: DocData = {
        lines: [
          { text: 'a', ribbon: RibbonKind.BLACK },
          { text: '', ribbon: RibbonKind.BLACK, photo: '/p1.jpg' },
          { text: 'b', ribbon: RibbonKind.BLACK },
        ],
        cursor: { line: 0, offset: 0 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      expect(m.toPlainText()).assertEqual('a\nb\n');
    });

    it('photo_row_does_not_affect_char_count_or_title', 0, () => {
      const data: DocData = {
        lines: [
          { text: '', ribbon: RibbonKind.BLACK, photo: '/p1.jpg' },
          { text: 'title', ribbon: RibbonKind.BLACK },
        ],
        cursor: { line: 1, offset: 5 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      expect(m.charCount()).assertEqual(5);
      expect(m.title('fallback')).assertEqual('title');
    });

    it('photo_only_doc_is_not_empty', 0, () => {
      const data: DocData = {
        lines: [{ text: '', ribbon: RibbonKind.BLACK, photo: '/p1.jpg' }],
        cursor: { line: 0, offset: 0 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      expect(m.isEmpty()).assertFalse();
      expect(m.toDocData().lines[0].photo).assertEqual('/p1.jpg');
    });

    it('insert_photo_after_photo_row_allows_consecutive_photos', 0, () => {
      doc.insertPhotoLine('/p1.jpg');
      expect(doc.getCursor().line).assertEqual(1);
      doc.insertPhotoLine('/p2.jpg');
      expect(doc.getLines().length).assertEqual(3);
      expect(doc.getLines()[1].photo).assertEqual('/p1.jpg');
      expect(doc.getLines()[2].photo).assertEqual('/p2.jpg');
      expect(doc.getCursor().line).assertEqual(2);
    });

    it('photo_row_ignores_text_on_construction', 0, () => {
      const data: DocData = {
        lines: [{ text: 'corrupt', ribbon: RibbonKind.BLACK, photo: '/p1.jpg' }],
        cursor: { line: 0, offset: 0 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      expect(m.getLines()[0].text).assertEqual('');
      expect(m.getLines()[0].photo).assertEqual('/p1.jpg');
    });

    it('old_doc_line_without_photo_is_text_line', 0, () => {
      const data: DocData = {
        lines: [{ text: 'old', ribbon: RibbonKind.BLACK }],
        cursor: { line: 0, offset: 3 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      expect(m.getLines()[0].photo === undefined).assertTrue();
      expect(m.getLines()[0].text).assertEqual('old');
    });

    it('archived_sheets_keep_photo_rows', 0, () => {
      const data: DocData = {
        lines: [{ text: 'now', ribbon: RibbonKind.BLACK }],
        cursor: { line: 0, offset: 3 },
        meta: emptyDoc().meta,
        sheets: [[{ text: '', ribbon: RibbonKind.BLACK, photo: '/old.jpg' }]],
      };
      const m: DocModel = new DocModel(data);
      expect(m.getSheets().length).assertEqual(1);
      expect(m.getSheets()[0][0].photo).assertEqual('/old.jpg');
    });

    // ---- 打字页换色批：行内墨色分段 ----

    it('ribbon_change_mid_line_keeps_old_chars_color', 0, () => {
      doc.insertText('a', 40);
      doc.insertText('a', 40);
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('b', 40);
      doc.insertText('b', 40);
      const line = doc.getLines()[0];
      expect(line.text).assertEqual('aabb');
      expect(line.ribbon).assertEqual(RibbonKind.BLACK);
      expect(line.runs === undefined).assertFalse();
      expect(line.runs !== undefined && line.runs.length).assertEqual(2);
      if (line.runs !== undefined) {
        expect(line.runs[0].n).assertEqual(2);
        expect(line.runs[0].ribbon).assertEqual(RibbonKind.BLACK);
        expect(line.runs[1].n).assertEqual(2);
        expect(line.runs[1].ribbon).assertEqual(RibbonKind.RED);
      }
    });

    it('ribbon_change_on_empty_line_uses_new_color', 0, () => {
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('a', 40);
      const line = doc.getLines()[0];
      expect(line.ribbon).assertEqual(RibbonKind.RED);
      expect(line.runs === undefined).assertTrue();
    });

    it('backspace_removes_from_last_run', 0, () => {
      doc.insertText('a', 40);
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('b', 40);
      doc.backspace();
      const line = doc.getLines()[0];
      expect(line.text).assertEqual('a');
      expect(line.ribbon).assertEqual(RibbonKind.BLACK);
      expect(line.runs === undefined).assertTrue();
    });

    it('newline_splits_runs_between_lines', 0, () => {
      doc.insertText('a', 40);
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('b', 40);
      doc.setCursor({ line: 0, offset: 1 });
      doc.newline();
      expect(doc.getLines()[0].text).assertEqual('a');
      expect(doc.getLines()[1].text).assertEqual('b');
      expect(doc.getLines()[1].ribbon).assertEqual(RibbonKind.RED);
    });

    it('merge_line_backspace_keeps_both_run_colors', 0, () => {
      doc.insertText('a', 40);
      doc.newline();
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('b', 40);
      doc.setCursor({ line: 1, offset: 0 });
      doc.backspace();
      const line = doc.getLines()[0];
      expect(line.text).assertEqual('ab');
      expect(line.runs !== undefined && line.runs.length).assertEqual(2);
      if (line.runs !== undefined) {
        expect(line.runs[0].ribbon).assertEqual(RibbonKind.BLACK);
        expect(line.runs[1].ribbon).assertEqual(RibbonKind.RED);
      }
    });

    it('old_doc_without_runs_stays_single_color', 0, () => {
      const data: DocData = {
        lines: [{ text: 'old', ribbon: RibbonKind.BLUE }],
        cursor: { line: 0, offset: 3 },
        meta: emptyDoc().meta,
      };
      const m: DocModel = new DocModel(data);
      expect(m.getLines()[0].runs === undefined).assertTrue();
      expect(m.getLines()[0].ribbon).assertEqual(RibbonKind.BLUE);
    });

    // ---- 打字页换字体批：软换行续行合并 ----

    it('soft_newline_marks_continuation_and_merges', 0, () => {
      doc.insertText('a', 40);
      const out = doc.newline(true);
      expect(out.lineBreak).assertTrue();
      doc.insertText('b', 40);
      expect(doc.getLines()[1].soft === true).assertTrue();
      const merged = doc.mergeSoftLines();
      expect(merged).assertEqual(1);
      expect(doc.getLines().length).assertEqual(1);
      expect(doc.getLines()[0].text).assertEqual('ab');
    });

    it('explicit_newline_is_not_merged', 0, () => {
      doc.insertText('a', 40);
      doc.newline();
      doc.insertText('b', 40);
      expect(doc.getLines()[1].soft === undefined).assertTrue();
      expect(doc.mergeSoftLines()).assertEqual(0);
      expect(doc.getLines().length).assertEqual(2);
    });

    it('split_line_marks_tail_soft_and_keeps_runs', 0, () => {
      doc.insertText('a', 40);
      doc.setRibbon(RibbonKind.RED);
      doc.insertText('b', 40);
      doc.insertText('c', 40);
      doc.splitLineAt(0, 1);
      expect(doc.getLines().length).assertEqual(2);
      expect(doc.getLines()[1].text).assertEqual('bc');
      expect(doc.getLines()[1].soft === true).assertTrue();
      expect(doc.getLines()[1].ribbon).assertEqual(RibbonKind.RED);
    });
  });

  // ---- P1：3D 查看器纯逻辑 ----

  describe('ViewerCore', () => {
    it('preset_table_has_six_ordered_entries', 0, () => {
      expect(presetCount()).assertEqual(6);
      const p0 = presetAt(0);
      expect(p0 !== null).assertTrue();
      if (p0 !== null) { expect(p0.key).assertEqual('front'); }
      const p1 = presetAt(1);
      if (p1 !== null) { expect(p1.key).assertEqual('right_front'); }
      const p2 = presetAt(2);
      if (p2 !== null) { expect(p2.key).assertEqual('left'); }
      const p3 = presetAt(3);
      if (p3 !== null) { expect(p3.key).assertEqual('back'); }
      const p4 = presetAt(4);
      if (p4 !== null) { expect(p4.key).assertEqual('top'); }
      const p5 = presetAt(5);
      if (p5 !== null) { expect(p5.key).assertEqual('keyboard'); }
    });

    it('preset_lookup_rejects_out_of_range', 0, () => {
      expect(presetAt(-1) === null).assertTrue();
      expect(presetAt(6) === null).assertTrue();
      expect(presetLabelKey(-1)).assertEqual('');
      expect(presetLabelKey(6)).assertEqual('');
    });

    it('preset_label_keys_follow_naming_rule', 0, () => {
      expect(presetLabelKey(0)).assertEqual('viewer_preset_front');
      expect(presetLabelKey(1)).assertEqual('viewer_preset_right_front');
      expect(presetLabelKey(5)).assertEqual('viewer_preset_keyboard');
    });

    it('part_table_maps_six_nodes_to_string_keys', 0, () => {
      expect(partCount()).assertEqual(6);
      const body = partByNode('body_frame');
      expect(body !== null).assertTrue();
      if (body !== null) { expect(body.labelKey).assertEqual('viewer_part_body_frame'); }
      const basket = partByNode('typebar_basket');
      expect(basket !== null).assertTrue();
      if (basket !== null) { expect(basket.labelKey).assertEqual('viewer_part_typebar_basket'); }
      const kb = partByNode('keyboard');
      expect(kb !== null).assertTrue();
      if (kb !== null) { expect(kb.descKey).assertEqual('viewer_part_keyboard_desc'); }
      expect(partIndexOfNode('paper_sheet')).assertEqual(5);
      expect(partIndexOfNode('carriage_platen')).assertEqual(3);
    });

    it('part_lookup_rejects_unknown_node', 0, () => {
      expect(partByNode('nope') === null).assertTrue();
      expect(partIndexOfNode('nope')).assertEqual(-1);
    });

    it('part_names_avoid_banned_words', 0, () => {
      const banned: string[] = ['字杆篮', '字篮', '字杆', '旋钮'];
      for (let i = 0; i < VIEWER_PARTS.length; i++) {
        for (let k = 0; k < banned.length; k++) {
          expect(VIEWER_PARTS[i].labelKey.indexOf(banned[k]) < 0).assertTrue();
        }
      }
    });

    it('default_rig_has_no_chip_selected', 0, () => {
      const m = modelForKind('1920s-upright');
      const s = defaultRig(m);
      expect(s.chipIndex).assertEqual(-1);
      expect(s.yaw).assertEqual(DEFAULT_YAW);
      expect(s.elev).assertEqual(DEFAULT_ELEV);
      expect(s.dist).assertEqual(m.defaultDist);
    });

    it('apply_preset_selects_chip_and_sets_camera', 0, () => {
      const m = modelForKind('1920s-upright');
      const s = rigApplyPreset(defaultRig(m), m, 2);
      expect(s.chipIndex).assertEqual(2);
      const p2 = presetAt(2);
      expect(p2 !== null).assertTrue();
      if (p2 !== null) {
        expect(s.yaw).assertEqual(p2.yaw);
        expect(s.dist).assertEqual(presetDist(m, 2));
      }
    });

    it('apply_preset_invalid_index_is_noop', 0, () => {
      const m = modelForKind('1920s-upright');
      const before = rigApplyPreset(defaultRig(m), m, 1);
      const after = rigApplyPreset(before, m, 99);
      expect(after.chipIndex).assertEqual(1);
    });

    it('manual_orbit_clears_chip_and_rotates', 0, () => {
      const m = modelForKind('1920s-upright');
      const selected = rigApplyPreset(defaultRig(m), m, 0);
      const s = rigOrbit(selected, 10);
      expect(s.chipIndex).assertEqual(-1);
      expect(Math.abs(s.yaw - (selected.yaw + 0.1)) < 1e-9).assertTrue();
    });

    it('manual_pitch_clears_chip_and_clamps', 0, () => {
      const m = modelForKind('1920s-upright');
      const selected = rigApplyPreset(defaultRig(m), m, 0);
      expect(rigPitch(selected, 5).chipIndex).assertEqual(-1);
      expect(rigPitch(defaultRig(m), -100000).elev).assertEqual(MAX_ELEV);
      expect(rigPitch(defaultRig(m), 100000).elev).assertEqual(-MAX_ELEV);
    });

    it('manual_zoom_clears_chip_and_clamps', 0, () => {
      const m = modelForKind('1920s-upright');
      const selected = rigApplyPreset(defaultRig(m), m, 0);
      expect(rigZoom(selected, m, 2).chipIndex).assertEqual(-1);
      expect(rigZoom(defaultRig(m), m, 100).dist).assertEqual(m.minDist);
      expect(rigZoom(defaultRig(m), m, 0.01).dist).assertEqual(m.maxDist);
      expect(rigZoom(defaultRig(m), m, 0).dist).assertEqual(m.defaultDist);
    });

    it('zoom_damping_reduces_distance_change', 0, () => {
      // P3：捏合灵敏度偏高，dist 按 ratio^ZOOM_SENSITIVITY 变化（阻尼 < 1）。
      const m = modelForKind('1920s-upright');
      const damped = rigZoom(defaultRig(m), m, 1.1).dist;
      expect(damped < m.defaultDist).assertTrue();
      expect(damped > m.defaultDist / 1.1).assertTrue();
      expect(ZOOM_SENSITIVITY > 0 && ZOOM_SENSITIVITY < 1).assertTrue();
    });

    it('reset_clears_chip_and_restores_default_view', 0, () => {
      const m = modelForKind('1920s-upright');
      let s = rigApplyPreset(defaultRig(m), m, 4);
      s = rigOrbit(s, 30);
      s = rigZoom(s, m, 1.5);
      const r = rigReset(m);
      expect(r.chipIndex).assertEqual(-1);
      expect(r.yaw).assertEqual(DEFAULT_YAW);
      expect(r.elev).assertEqual(DEFAULT_ELEV);
      expect(r.dist).assertEqual(m.defaultDist);
    });

    // ---- P3：逐台取景表查表 ----

    it('five_kinds_have_complete_camera_tables', 0, () => {
      expect(modelKinds().length).assertEqual(5);
      const kinds: string[] = ['1920s-upright', '1930s-portable', '1950s-streamlined',
        '1960s-electric', '2020s-modern'];
      for (let k = 0; k < kinds.length; k++) {
        const m = modelForKind(kinds[k]);
        expect(m.kind).assertEqual(kinds[k]);
        expect(m.presetDists.length).assertEqual(6);
        expect(m.parts.length).assertEqual(6);
        expect(m.defaultDist > 0).assertTrue();
        // P3 遗留：MIN_DIST 0.32 过近，逐台最近距离一律大于 0.32。
        expect(m.minDist > 0.32).assertTrue();
        expect(m.minDist < m.defaultDist).assertTrue();
        expect(m.maxDist > m.defaultDist).assertTrue();
        for (let i = 0; i < m.presetDists.length; i++) {
          expect(m.presetDists[i] > 0).assertTrue();
          expect(m.presetDists[i] >= m.minDist).assertTrue();
          expect(m.presetDists[i] <= m.maxDist).assertTrue();
        }
        for (let i = 0; i < m.parts.length; i++) {
          expect(m.parts[i].radius > 0).assertTrue();
        }
      }
    });

    it('preset_distance_lookup_is_per_kind', 0, () => {
      const a = modelForKind('1920s-upright');
      const b = modelForKind('1930s-portable');
      expect(presetDist(a, 0)).assertEqual(a.presetDists[0]);
      expect(presetDist(b, 0)).assertEqual(b.presetDists[0]);
      expect(presetDist(a, 0) !== presetDist(b, 0)).assertTrue();
      expect(presetDist(a, -1)).assertEqual(a.defaultDist);
      expect(presetDist(a, 6)).assertEqual(a.defaultDist);
    });

    it('keyboard_preset_is_closest_on_every_kind', 0, () => {
      const kinds: string[] = ['1920s-upright', '1930s-portable', '1950s-streamlined',
        '1960s-electric', '2020s-modern'];
      for (let k = 0; k < kinds.length; k++) {
        const m = modelForKind(kinds[k]);
        for (let i = 0; i < 5; i++) {
          expect(presetDist(m, 5) < presetDist(m, i)).assertTrue();
        }
      }
    });

    it('unknown_kind_falls_back_to_1920s', 0, () => {
      const m = modelForKind('1999s-nope');
      expect(m.kind).assertEqual('1920s-upright');
      expect(m === VIEWER_MODELS['1920s-upright']).assertTrue();
    });

    // ---- P2：爆炸位移表查表 ----

    it('explode_amount_clamps_to_unit', 0, () => {
      expect(explodeAmount(0)).assertEqual(0);
      expect(explodeAmount(50)).assertEqual(0.5);
      expect(explodeAmount(100)).assertEqual(1);
      expect(explodeAmount(-10)).assertEqual(0);
      expect(explodeAmount(150)).assertEqual(1);
      expect(explodeAmount(Number.NaN)).assertEqual(0);
    });

    it('explode_offset_table_matches_preview_values', 0, () => {
      // 50%：位移＝explodeDir × 0.5（preview.html PART_DEFINITIONS）。
      const body = partExplodeOffset(0, 0.5);
      expect(body.x).assertEqual(0);
      expect(Math.abs(body.y - (-0.01)) < 1e-9).assertTrue();
      expect(Math.abs(body.z - 0.005) < 1e-9).assertTrue();
      const basket = partExplodeOffset(2, 1);
      expect(basket.x).assertEqual(0);
      expect(Math.abs(basket.y - 0.03) < 1e-9).assertTrue();
      expect(Math.abs(basket.z - 0.07) < 1e-9).assertTrue();
      const paper = partExplodeOffset(5, 0.25);
      expect(Math.abs(paper.y - 0.0275) < 1e-9).assertTrue();
      expect(Math.abs(paper.z - (-0.015)) < 1e-9).assertTrue();
    });

    it('explode_offset_zero_at_rest_and_invalid_index', 0, () => {
      const rest = partExplodeOffset(3, 0);
      expect(rest.x).assertEqual(0);
      expect(rest.y).assertEqual(0);
      expect(rest.z).assertEqual(0);
      const bad = partExplodeOffset(99, 1);
      expect(bad.x).assertEqual(0);
      expect(bad.y).assertEqual(0);
      expect(bad.z).assertEqual(0);
    });

    it('node_explode_offset_looks_up_by_node_name', 0, () => {
      const kb = nodeExplodeOffset('keyboard', 0.5);
      expect(Math.abs(kb.z - 0.045) < 1e-9).assertTrue();
      const unknown = nodeExplodeOffset('nope', 1);
      expect(unknown.x).assertEqual(0);
      expect(unknown.y).assertEqual(0);
      expect(unknown.z).assertEqual(0);
    });

    // ---- P2：节点到零件映射 ----

    it('every_part_node_maps_back_to_its_index', 0, () => {
      for (let i = 0; i < VIEWER_PARTS.length; i++) {
        expect(partIndexOfNode(VIEWER_PARTS[i].node)).assertEqual(i);
      }
    });

    // ---- P2：点选高亮框住 ----

    it('part_focus_uses_per_kind_center_and_radius', 0, () => {
      const m = modelForKind('1920s-upright');
      const f = partFocus(m, 2, 0);
      expect(f !== null).assertTrue();
      if (f !== null) {
        const pm = partMetricAt(m, 2);
        expect(pm !== null).assertTrue();
        if (pm !== null) {
          expect(f.targetX).assertEqual(pm.centerX);
          expect(f.targetY).assertEqual(pm.centerY);
          expect(f.targetZ).assertEqual(pm.centerZ);
          // P3：小部件距离＝max(自身半径×3.4, 整机半径×1.5, 最近距离)，不再贴进部件内部。
          let want: number = pm.radius * HIGHLIGHT_RADIUS_FACTOR;
          const floor: number = m.radius * HIGHLIGHT_MIN_MODEL_FACTOR;
          if (want < floor) { want = floor; }
          if (want < m.minDist) { want = m.minDist; }
          expect(Math.abs(f.dist - want) < 1e-9).assertTrue();
          expect(f.dist > pm.radius * 1.5).assertTrue();
          // P3：内部零件固定抬高俯角，避免前方键盘/纸张遮挡。
          expect(f.yaw).assertEqual(0);
          expect(Math.abs(f.elev - 44 * Math.PI / 180) < 1e-9).assertTrue();
          expect(f.elev > DEFAULT_ELEV).assertTrue();
        }
      }
      expect(partFocus(m, -1, 0) === null).assertTrue();
      expect(partFocus(m, 6, 0) === null).assertTrue();
    });

    it('part_focus_differs_by_kind', 0, () => {
      const a = partFocus(modelForKind('1920s-upright'), 3, 0);
      const b = partFocus(modelForKind('1930s-portable'), 3, 0);
      expect(a !== null && b !== null).assertTrue();
      if (a !== null && b !== null) {
        expect(a.targetY !== b.targetY).assertTrue();
        expect(a.dist !== b.dist).assertTrue();
      }
    });

    it('part_focus_tracks_explosion_offset', 0, () => {
      const m = modelForKind('1920s-upright');
      const f = partFocus(m, 5, 1);
      expect(f !== null).assertTrue();
      if (f !== null) {
        expect(Math.abs(f.targetY - (0.2769 + 0.11)) < 1e-9).assertTrue();
        expect(Math.abs(f.targetZ - (-0.0968 - 0.06)) < 1e-9).assertTrue();
      }
    });

    it('highlight_pulse_constants_are_documented_values', 0, () => {
      expect(HIGHLIGHT_PULSE_SCALE).assertEqual(0.03);
      expect(HIGHLIGHT_PULSE_MS).assertEqual(480);
    });

    // ---- P2：点选/爆炸状态机 ----

    it('default_interaction_is_whole_machine_no_pick', 0, () => {
      const s = defaultInteraction();
      expect(s.explodePercent).assertEqual(0);
      expect(s.selectedPart).assertEqual(-1);
    });

    it('interaction_explode_clamps_and_keeps_pick', 0, () => {
      let s = interactionSelectPart(defaultInteraction(), 2);
      s = interactionSetExplode(s, 150);
      expect(s.explodePercent).assertEqual(100);
      expect(s.selectedPart).assertEqual(2);
      expect(interactionSetExplode(s, -5).explodePercent).assertEqual(0);
      expect(interactionSetExplode(s, Number.NaN).explodePercent).assertEqual(0);
    });

    it('interaction_select_rejects_invalid_index', 0, () => {
      expect(interactionSelectPart(defaultInteraction(), 3).selectedPart).assertEqual(3);
      expect(interactionSelectPart(defaultInteraction(), -1).selectedPart).assertEqual(-1);
      expect(interactionSelectPart(defaultInteraction(), 6).selectedPart).assertEqual(-1);
    });

    it('interaction_clear_pick_keeps_explode', 0, () => {
      let s = interactionSetExplode(defaultInteraction(), 40);
      s = interactionSelectPart(s, 1);
      const cleared = interactionClearPick(s);
      expect(cleared.selectedPart).assertEqual(-1);
      expect(cleared.explodePercent).assertEqual(40);
    });

    it('interaction_reset_clears_explode_and_pick', 0, () => {
      let s = interactionSetExplode(defaultInteraction(), 70);
      s = interactionSelectPart(s, 4);
      const r = interactionReset(s);
      expect(r.explodePercent).assertEqual(0);
      expect(r.selectedPart).assertEqual(-1);
    });

    it('reset_clears_view_explode_and_highlight_together', 0, () => {
      // 复位＝视角（rigReset）＋爆炸＋高亮（interactionReset）三路全清。
      const m = modelForKind('1920s-upright');
      let rig = rigApplyPreset(defaultRig(m), m, 3);
      rig = rigOrbit(rig, 25);
      let inter = interactionSetExplode(defaultInteraction(), 80);
      inter = interactionSelectPart(inter, 2);
      const rigAfter = rigReset(m);
      const interAfter = interactionReset(inter);
      expect(rigAfter.chipIndex).assertEqual(-1);
      expect(rigAfter.yaw).assertEqual(DEFAULT_YAW);
      expect(rigAfter.elev).assertEqual(DEFAULT_ELEV);
      expect(rigAfter.dist).assertEqual(m.defaultDist);
      expect(interAfter.explodePercent).assertEqual(0);
      expect(interAfter.selectedPart).assertEqual(-1);
    });
  });
}
