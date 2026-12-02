import { describe, beforeEach, it, expect } from '@ohos/hypium';
import { DocModel, emptyDoc } from '../main/ets/model/DocModelCore';
import { DocData, MachineKind, RibbonKind } from '../main/ets/model/DocModel';
import { photoFileName, randomHex4 } from '../main/ets/model/PhotoNaming';
import {
  VIEWER_PARTS,
  presetCount, presetAt, presetLabelKey,
  partCount, partByNode, partIndexOfNode,
  defaultRig, rigApplyPreset, rigOrbit, rigPitch, rigZoom, rigReset,
  DEFAULT_DIST, DEFAULT_ELEV, DEFAULT_YAW, MIN_DIST, MAX_DIST, MAX_ELEV,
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
      const s = defaultRig();
      expect(s.chipIndex).assertEqual(-1);
      expect(s.yaw).assertEqual(DEFAULT_YAW);
      expect(s.elev).assertEqual(DEFAULT_ELEV);
      expect(s.dist).assertEqual(DEFAULT_DIST);
    });

    it('apply_preset_selects_chip_and_sets_camera', 0, () => {
      const s = rigApplyPreset(defaultRig(), 2);
      expect(s.chipIndex).assertEqual(2);
      const p2 = presetAt(2);
      expect(p2 !== null).assertTrue();
      if (p2 !== null) {
        expect(s.yaw).assertEqual(p2.yaw);
        expect(s.dist).assertEqual(p2.dist);
      }
    });

    it('apply_preset_invalid_index_is_noop', 0, () => {
      const before = rigApplyPreset(defaultRig(), 1);
      const after = rigApplyPreset(before, 99);
      expect(after.chipIndex).assertEqual(1);
    });

    it('manual_orbit_clears_chip_and_rotates', 0, () => {
      const selected = rigApplyPreset(defaultRig(), 0);
      const s = rigOrbit(selected, 10);
      expect(s.chipIndex).assertEqual(-1);
      expect(Math.abs(s.yaw - (selected.yaw + 0.1)) < 1e-9).assertTrue();
    });

    it('manual_pitch_clears_chip_and_clamps', 0, () => {
      const selected = rigApplyPreset(defaultRig(), 0);
      expect(rigPitch(selected, 5).chipIndex).assertEqual(-1);
      expect(rigPitch(defaultRig(), -100000).elev).assertEqual(MAX_ELEV);
      expect(rigPitch(defaultRig(), 100000).elev).assertEqual(-MAX_ELEV);
    });

    it('manual_zoom_clears_chip_and_clamps', 0, () => {
      const selected = rigApplyPreset(defaultRig(), 0);
      expect(rigZoom(selected, 2).chipIndex).assertEqual(-1);
      expect(rigZoom(defaultRig(), 100).dist).assertEqual(MIN_DIST);
      expect(rigZoom(defaultRig(), 0.01).dist).assertEqual(MAX_DIST);
      expect(rigZoom(defaultRig(), 0).dist).assertEqual(DEFAULT_DIST);
    });

    it('reset_clears_chip_and_restores_default_view', 0, () => {
      let s = rigApplyPreset(defaultRig(), 4);
      s = rigOrbit(s, 30);
      s = rigZoom(s, 1.5);
      const r = rigReset(s);
      expect(r.chipIndex).assertEqual(-1);
      expect(r.yaw).assertEqual(DEFAULT_YAW);
      expect(r.elev).assertEqual(DEFAULT_ELEV);
      expect(r.dist).assertEqual(DEFAULT_DIST);
    });
  });
}
