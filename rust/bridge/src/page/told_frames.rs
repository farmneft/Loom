use super::frame::Writer;
use loom_runtime::{hashing::Map, session::Session};

const MOST_BYTES: usize = 4 << 20;

type Context = Option<(u64, loom_runtime::display::Grid, bool, bool, super::FieldHost)>;

#[derive(Default)]
pub(super) struct ToldFrames {
    page: Option<(u64, Context)>,
    parts: Map<(u32, bool), std::ops::Range<usize>>,
    bytes: Vec<u8>,
}

struct OpenRow {
    list: usize,
    index: u32,
    at: u32,
    start: usize,
    stays: bool,
}

pub(super) struct Telling<'a> {
    told: &'a mut ToldFrames,
    asked: std::iter::Peekable<std::vec::IntoIter<u32>>,
    row: Option<OpenRow>,
    lists: Vec<(u32, usize, Vec<u32>)>,
}

impl ToldFrames {
    pub(super) fn tell(&mut self, session: &Session<'_>, context: Context, mut asked: Vec<u32>) -> Telling<'_> {
        let page = Some((session.revision(), context));
        if self.page != page || self.bytes.len() > MOST_BYTES {
            self.parts.clear();
            self.bytes.clear();
        }
        self.page = page;
        asked.sort_unstable();
        asked.dedup();
        Telling { told: self, asked: asked.into_iter().peekable(), row: None, lists: Vec::new() }
    }

    fn repeats(&mut self, part: (u32, bool), bytes: &[u8]) -> bool {
        if let Some(told) = self.parts.get(&part).map(|at| &mut self.bytes[at.clone()])
            && told.len() == bytes.len()
        {
            if told == bytes { return true; }
            told.copy_from_slice(bytes);
            return false;
        }
        let start = self.bytes.len();
        self.bytes.extend_from_slice(bytes);
        self.parts.insert(part, start..self.bytes.len());
        false
    }
}

impl Telling<'_> {
    pub(super) fn enter(&mut self, session: &Session<'_>, at: u32, w: &mut Writer) {
        let item = &session.instances()[at as usize];
        if self.row.as_ref().is_some_and(|row| item.parent.is_none_or(|parent| parent < row.at)) { self.close(w); }
        if self.row.is_none()
            && let (Some(parent), Some(index)) = (item.parent, item.row_index)
            && let Some(list) = self.lists.iter().rposition(|list| list.0 == parent)
        {
            self.row = Some(OpenRow { list, index, at, start: w.0.len(), stays: true });
        }
        if self.asked.next_if_eq(&at).is_some() { self.keep_row(); }
    }

    pub(super) fn keep_row(&mut self) {
        if let Some(row) = &mut self.row { row.stays = false; }
    }

    pub(super) fn knows_table(&mut self, at: u32, table: &[u8]) -> bool {
        self.told.repeats((at, true), table)
    }

    pub(super) fn rows(&mut self, at: u32, indices: &[u32], w: &mut Writer) -> Option<()> {
        self.lists.push((at, w.0.len(), indices.to_vec()));
        w.count(indices.len())?;
        for &index in indices { w.u32(index)?; }
        Some(())
    }

    fn close(&mut self, w: &mut Writer) {
        let Some(row) = self.row.take() else { return };
        let repeats = self.told.repeats((row.at, false), &w.0[row.start..]);
        if repeats && row.stays {
            w.0.truncate(row.start);
            self.lists[row.list].2.retain(|&index| index != row.index);
        }
    }

    pub(super) fn finish(mut self, w: &mut Writer) -> Option<()> {
        self.close(w);
        for (_, start, indices) in self.lists.into_iter().rev() {
            let count = u32::from_le_bytes(w.0.get(start..start + 4)?.try_into().ok()?) as usize;
            if count == indices.len() { continue; }
            let mut rows = Writer(Vec::with_capacity(4 + 4 * indices.len()));
            rows.count(indices.len())?;
            for index in indices { rows.u32(index)?; }
            w.0.splice(start..start + 4 + 4 * count, rows.0);
        }
        Some(())
    }
}

#[cfg(test)]
mod tests {
    use super::super::{Input, host, motion_tests, queries::query, state_tests::ask, with_page_snapshot};
    use std::{cell::RefCell, collections::BTreeMap};

    const PAGE: &str = r#"
        state rows = range(60)
        state wide = 3
        state title = "Chats"
        VStack(spacing: 0) {
            Text(title).frame(height: 20)
            ScrollView { List(spacing: 0) { for row in rows key row {
                HStack(spacing: 4) {
                    Text("row \(row)")
                    Rect().frame(width: row == wide ? 30 : 10, height: row == wide ? 14 : 10)
                    if row % 7 == 2 { ScrollView(.horizontal) { HStack { for n in range(6) key n { Rect().frame(width: 40, height: 10) } } }.frame(width: 60) }
                }.padding(v: row % 3)
            } } }.grow()
        }
        on turn(row) { wide = row }
        on name(text) { title = text }
        on cut() { rows = range(50) }
    "#;

    fn int(n: i64) -> Vec<u8> { [&[3][..], &n.to_le_bytes()].concat() }
    fn num(n: f64) -> Vec<u8> { [&[4][..], &n.to_le_bytes()].concat() }
    fn text(s: &str) -> Vec<u8> { [&[5][..], &(s.len() as u32).to_le_bytes(), s.as_bytes()].concat() }
    fn list(all: &[Vec<u8>]) -> Vec<u8> { [&[6][..], &(all.len() as u32).to_le_bytes(), &all.concat()].concat() }

    thread_local! { static ASKED: RefCell<Vec<u32>> = const { RefCell::new(Vec::new()) }; }

    extern "C" fn answer(_: u64, kind: u32, request: u64, _: usize) {
        if kind == host::PROJECTED_LEAF {
            let question = crate::find::<Vec<u8>>(request).unwrap();
            ASKED.with_borrow_mut(|asked| asked.push(u32::from_le_bytes(question[..4].try_into().unwrap())));
        } else if matches!(kind, host::TEXT | host::TEXT_SIZE | host::PICTURE | host::CONTROL) {
            host::answer(request, Some(&[b"LPI1".to_vec(), list(&[num(40.), num(16.)])].concat()));
        }
    }

    #[derive(Default, PartialEq, Debug)]
    struct Seen {
        records: BTreeMap<u32, Vec<u8>>,
        tables: BTreeMap<u32, Vec<u8>>,
    }

    struct Reply<'a> { bytes: &'a [u8], at: usize }

    impl Reply<'_> {
        fn skip(&mut self, count: usize) { self.at += count; assert!(self.at <= self.bytes.len()); }
        fn count(&mut self) -> usize { self.skip(4); u32::from_le_bytes(self.bytes[self.at - 4..self.at].try_into().unwrap()) as usize }

        fn adopt(&mut self, at: u32, children: &BTreeMap<u32, Vec<(u32, Option<u32>)>>, seen: &mut Seen) {
            let start = self.at;
            self.skip(4);
            let (kind, flags) = (self.bytes[self.at], self.bytes[self.at + 1]);
            self.skip(38 + if flags & 4 != 0 { 48 } else { 0 } + if flags & 16 != 0 { 33 } else { 0 });
            if kind == loom_runtime::layout::tree::Kind::Text as u8 { self.skip(8); }
            if flags & 32 != 0 { self.skip(33); }
            let mut record = self.bytes[start..self.at].to_vec();
            record[5] &= !64;
            if flags & 64 != 0 {
                let from = self.at;
                let cells = self.count();
                self.skip(if cells > 0 { 72 } else { 32 });
                let rows = self.count();
                self.skip(16 * rows);
                let headers = self.count();
                self.skip(4 * headers);
                seen.tables.insert(at, self.bytes[from..self.at].to_vec());
            }
            let mut told = None;
            if flags & 8 != 0 {
                let from = self.at;
                self.skip(9);
                let nodes = self.count();
                self.skip(4 * nodes + 20);
                record.extend(&self.bytes[from..self.at]);
                let rows = self.count();
                told = Some((0..rows).map(|_| self.count() as u32).collect::<Vec<_>>());
            }
            seen.records.insert(at, record);
            for &(child, index) in children.get(&at).into_iter().flatten() {
                if told.as_ref().is_none_or(|told| told.contains(&index.unwrap())) { self.adopt(child, children, seen); }
            }
        }
    }

    struct Host { page: u64, seen: Seen, revision: Option<i64>, whole: bool }

    impl Host {
        fn new(whole: bool) -> Self {
            let settings = list(&[num(120.), num(200.), num(0.), num(1.), num(2.), int(0), vec![0], int(1)]);
            let opening = [b"LPI1".to_vec(), list(&[settings, list(&[]), list(&[]), vec![7, 0, 0, 0, 0], vec![0]])].concat();
            let page = super::super::open_hosted(Some(&motion_tests::test_document(PAGE)), 2, Some(&opening), host::Asker::new(1, answer));
            assert_eq!(page.state, crate::DONE);
            Self { page: page.id, seen: Seen::default(), revision: None, whole }
        }

        fn elements(&mut self) {
            let since = if self.whole { None } else { self.revision };
            let tree = query(self.page, &[Input::Text("elements"), since.map_or(Input::Null, Input::Int)]).unwrap();
            let revision = Some(i64::from_le_bytes(tree[16..24].try_into().unwrap()));
            if std::mem::replace(&mut self.revision, revision) != revision { self.seen = Seen::default(); }
        }

        fn place(&mut self, width: f64, scrolled: [f64; 2]) -> usize {
            self.elements();
            let prior = with_page_snapshot(self.page, |s| s.session.instances().iter().enumerate().filter(|(_, item)| matches!(item.kind, 12 | 30)).enumerate().map(|(at, (index, item))| {
                let e = s.layout.element(index);
                let at = if at == 0 { [0., scrolled[0]] } else { [scrolled[1], 0.] };
                if self.seen.records.get(&(index as u32)).is_some_and(|told| told[58..74] != [at[0].to_le_bytes(), at[1].to_le_bytes()].concat()) {
                    self.seen.records.remove(&(index as u32));
                }
                let stuck = e.is_some_and(|e| s.layout.layout.tree.sticks_to_bottom(e));
                list(&[int(item.node.0.into()), int(item.identity.0 as i64), num(at[0]), num(at[1]), int(0), int(0), num(0.), num(f64::NAN), vec![1], vec![1 + u8::from(stuck)]])
            }).collect::<Vec<_>>()).unwrap();
            let surface = list(&[num(width), num(200.), num(1.), num(1.), num(2.), int(0), vec![0], int(1)]);
            let options = list(&[vec![1], vec![1], vec![1], num(250.), int(16384), int(64), vec![1], list(&[])]);
            ASKED.take();
            ask(self.page, &[text("place"), surface, options, list(&prior), list(&[]), vec![2], int(0), vec![0]]).unwrap();
            let frames = query(self.page, &[Input::Text("placedFrames")]).unwrap();
            self.elements();
            for leaf in ASKED.take() { self.seen.records.remove(&leaf); }
            let children = with_page_snapshot(self.page, |s| {
                let mut children = BTreeMap::<u32, Vec<_>>::new();
                for (at, item) in s.session.instances().iter().enumerate() {
                    if let Some(parent) = item.parent { children.entry(parent).or_default().push((at as u32, item.row_index)); }
                }
                children
            }).unwrap();
            let mut reply = Reply { bytes: &frames, at: 0 };
            reply.adopt(0, &children, &mut self.seen);
            assert_eq!(reply.at, frames.len());
            assert_eq!(self.seen.records.len(), children.values().map(Vec::len).sum::<usize>() + 1);
            frames.len()
        }
    }

    #[test]
    fn a_host_that_is_told_only_what_moved_holds_the_same_frames() {
        let mut hosts = [Host::new(false), Host::new(true)];
        let mut step = |width: f64, scrolled: [f64; 2], call: Option<(&str, Vec<u8>)>| {
            let sizes = hosts.each_mut().map(|host| {
                if let Some(("stale", _)) = &call {
                    query(host.page, &[Input::Text("staleText"), Input::List(&[Input::Int(0), Input::Int(3), Input::Int(4)])]).unwrap();
                } else if let Some((name, argument)) = &call {
                    ask(host.page, &[text("send"), int(1), list(&[int(1), text(name), list(&[argument.clone()])])]).unwrap();
                }
                host.place(width, scrolled)
            });
            assert_eq!(hosts[0].seen, hosts[1].seen, "{width} {scrolled:?} {call:?}");
            sizes
        };
        for _ in 0..4 { step(120., [0., 0.], None); }
        let [still, whole] = step(120., [0., 0.], None);
        assert!(still * 2 < whole, "{still} of {whole}");
        for at in 1..40 {
            let y = f64::from(at) * 9.;
            step(120., [y, 0.], None);
            step(120., [y, f64::from(at % 5) * 6.], None);
            match at % 8 {
                2 => { step(120., [y, 0.], Some(("turn", int(i64::from(at) / 2)))); }
                4 => { step(120., [y, 0.], Some(("name", text(&format!("title {at}"))))); }
                5 => { step(120., [y, 0.], Some(("stale", int(0)))); }
                7 => { for _ in 0..3 { step(120., [y, 900.], None); } }
                6 => { step(if at % 16 == 6 { 90. } else { 120. }, [y, 0.], None); }
                _ => {}
            }
            step(120., [y, 0.], None);
        }
        step(120., [360., 0.], Some(("cut", int(0))));
        step(120., [360., 0.], None);
        step(120., [9e5, 0.], None);
        step(120., [9e5, 0.], None);
        for host in hosts { assert!(crate::free(host.page)); }
    }
}
