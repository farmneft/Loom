use loom_runtime::{
    document::{Document, Instruction},
    layout::tree::Kind,
    model::{Node, NodeId, PropertyValue},
};

pub(crate) const ROWS_SIZED: u8 = 1;
pub(crate) const ROW_KEY_IS_LOCAL: u8 = 2;
pub(crate) const LIVE_SCROLL_STYLE: u8 = 4;
/// Also the bit of an element's flags in the reply about the elements.
pub(crate) const HOLDS_SCROLLS: u8 = 32;

/// What a host asks about the node of an element, worked out once for a page.
pub(crate) fn node_facts(document: &Document<'_>) -> Vec<u8> {
    let tree = &document.tree;
    let mut facts: Vec<u8> = tree.nodes.iter().map(|node| own(document, node)).collect();
    let mut known = vec![false; facts.len()];
    let mut left: Vec<(usize, bool)> = (0..facts.len()).map(|at| (at, false)).collect();
    while let Some((at, ready)) = left.pop() {
        if known[at] {
            continue;
        }
        let children = tree.nodes[at].children.slice(&tree.children).unwrap_or_default();
        let children = children.iter().map(|child| child.0 as usize).filter(|&child| child < facts.len());
        if !ready {
            left.push((at, true));
            left.extend(children.map(|child| (child, false)));
            continue;
        }
        let scrolls = |child: usize| {
            facts[child] & HOLDS_SCROLLS != 0
                || tree.node(NodeId(child as u32)).is_some_and(|node| scrolls(node.kind))
        };
        if { children }.any(scrolls) {
            facts[at] |= HOLDS_SCROLLS;
        }
        known[at] = true;
    }
    facts
}

fn scrolls(kind: u8) -> bool {
    matches!(Kind::from_code(kind), Some(Kind::Scroll | Kind::HScroll | Kind::TokenField))
}

fn own(document: &Document<'_>, node: &Node) -> u8 {
    let properties = node.properties.slice(&document.tree.properties).unwrap_or_default();
    let property = |key: u16| properties.iter().find(|p| p.key == key).map(|p| p.value);
    let mut facts = 0;
    if Kind::from_code(node.kind) == Some(Kind::ForEach) {
        if property(290).is_some() {
            facts |= ROWS_SIZED;
        }
        let local = match property(40) {
            None | Some(PropertyValue::Constant(_)) => true,
            Some(PropertyValue::Expression(expr)) => document
                .program
                .expressions
                .get(expr.0 as usize)
                .and_then(|range| range.slice(&document.program.instructions))
                .is_some_and(|code| {
                    code.iter().all(|instruction| match instruction {
                        Instruction::Local(slot) => *slot == node.locals,
                        Instruction::Slot(_) | Instruction::Call(..) | Instruction::Host(..) | Instruction::Apply(..) | Instruction::Each(..) => false,
                        _ => true,
                    })
                }),
            _ => false,
        };
        if local {
            facts |= ROW_KEY_IS_LOCAL;
        }
    }
    let live = |key: u16| matches!(property(key), Some(PropertyValue::Expression(_)));
    if Kind::from_code(node.kind) == Some(Kind::Scroll) && [236, 245, 246].into_iter().any(live) {
        facts |= LIVE_SCROLL_STYLE;
    }
    facts
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::page::state_tests::PointerPage;

    fn facts(source: &str) -> Vec<(u8, u8)> {
        let host = PointerPage::at_size(source, 0, [300, 600], 1., 0);
        let handle = crate::find::<crate::page::PageHandle>(host.0).unwrap();
        let live = handle.lock().unwrap();
        let document = live.as_ref().unwrap().page.session().document();
        document.tree.nodes.iter().map(|node| node.kind).zip(node_facts(document)).collect()
    }

    fn of(all: &[(u8, u8)], kind: Kind) -> Vec<u8> {
        all.iter().filter(|(k, _)| *k == kind as u8).map(|&(_, facts)| facts).collect()
    }

    #[test]
    fn only_branches_with_a_scroll_area_are_marked() {
        let all = facts("VStack { HStack { Text(\"a\") } Group { if true { ScrollView(.horizontal) { Text(\"b\") } } } }");
        assert_eq!(all.iter().filter(|(k, _)| *k == Kind::HStack as u8).map(|a| a.1 & HOLDS_SCROLLS).max(), Some(0));
        assert_eq!(of(&all, Kind::HScroll), [0]);
        assert!(of(&all, Kind::Conditional).iter().all(|f| f & HOLDS_SCROLLS != 0));
        assert!(all.first().is_some_and(|_| all.iter().any(|(k, f)| *k == Kind::VStack as u8 && f & HOLDS_SCROLLS != 0)));
    }

    #[test]
    fn a_list_tells_whether_its_rows_are_sized_and_its_keys_need_only_the_item() {
        let list = |source: &str| of(&facts(source), Kind::ForEach)[0] & (ROWS_SIZED | ROW_KEY_IS_LOCAL);
        assert_eq!(list("state items = [1]\nVStack { for i in items key i { Text(i) } }"), ROW_KEY_IS_LOCAL);
        assert_eq!(list("state items = [1]\nstate base = 2\nVStack { for i in items key i + base { Text(i) } }"), 0);
        assert_eq!(list("state items = [1]\nScrollView { LazyVStack { for i in items key i { Text(i) }.rowHeight(20) } }"), ROWS_SIZED | ROW_KEY_IS_LOCAL);
    }
}
