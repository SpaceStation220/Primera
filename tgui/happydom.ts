import { afterEach } from 'bun:test';
import { GlobalRegistrator } from '@happy-dom/global-registrator';

GlobalRegistrator.register();

// Compatibility shims for DOM API quirks in happy-dom 21.x.
{
  const originalNodeName = Object.getOwnPropertyDescriptor(
    Node.prototype,
    'nodeName',
  );
  const elementNodeName = Object.getOwnPropertyDescriptor(
    Element.prototype,
    'nodeName',
  );
  if (originalNodeName?.get && elementNodeName?.get) {
    Object.defineProperty(Node.prototype, 'nodeName', {
      configurable: true,
      enumerable: originalNodeName.enumerable ?? false,
      get() {
        switch (this.nodeType) {
          case 1:
            return elementNodeName.get!.call(this);
          case 2:
          case 10:
            return (this as { name?: string }).name ?? '';
          case 3:
            return '#text';
          case 4:
            return '#cdata-section';
          case 7:
            return (this as { target?: string }).target ?? '';
          case 8:
            return '#comment';
          case 9:
            return '#document';
          case 11:
            return '#document-fragment';
          default:
            return originalNodeName.get!.call(this);
        }
      },
    });
  }

  let docProto: object | null = Object.getPrototypeOf(document);
  while (docProto && !Object.hasOwn(docProto, 'createNodeIterator')) {
    docProto = Object.getPrototypeOf(docProto);
  }
  if (docProto) {
    const deepestLastChild = (node: Node): Node => {
      let current = node;
      while (current.lastChild) {
        current = current.lastChild;
      }
      return current;
    };

    const nextPreOrder = (root: Node, node: Node): Node | null => {
      if (node.firstChild) {
        return node.firstChild;
      }
      let current: Node | null = node;
      while (current && current !== root) {
        if (current.nextSibling) {
          return current.nextSibling;
        }
        current = current.parentNode;
      }
      return null;
    };

    const prevPreOrder = (root: Node, node: Node): Node | null => {
      if (node === root) {
        return null;
      }
      if (node.previousSibling) {
        return deepestLastChild(node.previousSibling);
      }
      return node.parentNode;
    };

    const isInsideRoot = (root: Node, node: Node | null): node is Node => {
      if (!node) {
        return false;
      }
      return node === root || root.contains(node);
    };

    const captureAnchorPath = (
      root: Node,
      node: Node,
    ): Array<{ node: Node; prev: Node | null }> => {
      const path: Array<{ node: Node; prev: Node | null }> = [];
      let current: Node | null = node;
      while (current && current !== root) {
        path.push({ node: current, prev: prevPreOrder(root, current) });
        current = current.parentNode;
      }
      path.push({ node: root, prev: null });
      path.reverse();
      return path;
    };

    const acceptNode = (
      node: Node,
      mask: number,
      filter: NodeFilter | null,
    ): boolean => {
      const bit = 1 << (node.nodeType - 1);
      if ((mask & bit) === 0) {
        return false;
      }
      if (!filter) {
        return true;
      }
      const result =
        typeof filter === 'function' ? filter(node) : filter.acceptNode(node);
      return result === 1;
    };

    Object.defineProperty(docProto, 'createNodeIterator', {
      configurable: true,
      writable: true,
      value(
        root: Node,
        whatToShow = 0xffffffff,
        filter: NodeFilter | null = null,
      ) {
        const mask = whatToShow >>> 0;
        let started = false;
        let referenceNode: Node = root;
        let pointerBeforeReference = true;
        let lastPath: Array<{ node: Node; prev: Node | null }> | null = null;

        const resolveNextStart = (): { candidate: Node | null } => {
          if (!started) {
            return { candidate: root };
          }
          if (!lastPath) {
            return {
              candidate: pointerBeforeReference
                ? referenceNode
                : nextPreOrder(root, referenceNode),
            };
          }
          for (let i = 1; i < lastPath.length; i++) {
            const entry = lastPath[i];
            if (!isInsideRoot(root, entry.node)) {
              const fallback = entry.prev;
              if (isInsideRoot(root, fallback)) {
                return { candidate: nextPreOrder(root, fallback) };
              }
              return { candidate: nextPreOrder(root, root) };
            }
          }
          return {
            candidate: pointerBeforeReference
              ? referenceNode
              : nextPreOrder(root, referenceNode),
          };
        };

        return {
          root,
          whatToShow: mask,
          filter,
          get referenceNode() {
            return referenceNode;
          },
          get pointerBeforeReferenceNode() {
            return pointerBeforeReference;
          },
          nextNode(): Node | null {
            let candidate = resolveNextStart().candidate;
            started = true;
            while (candidate) {
              if (acceptNode(candidate, mask, filter)) {
                referenceNode = candidate;
                pointerBeforeReference = false;
                lastPath = captureAnchorPath(root, candidate);
                return candidate;
              }
              candidate = nextPreOrder(root, candidate);
            }
            return null;
          },
          previousNode(): Node | null {
            let candidate: Node | null;
            if (!started) {
              return null;
            }
            if (isInsideRoot(root, referenceNode)) {
              candidate = pointerBeforeReference
                ? prevPreOrder(root, referenceNode)
                : referenceNode;
            } else {
              candidate = null;
            }
            while (candidate) {
              if (acceptNode(candidate, mask, filter)) {
                referenceNode = candidate;
                pointerBeforeReference = true;
                lastPath = captureAnchorPath(root, candidate);
                return candidate;
              }
              candidate = prevPreOrder(root, candidate);
            }
            return null;
          },
          detach() {},
        };
      },
    });
  }
}

const { cleanup } = await import('@testing-library/react');

afterEach(cleanup);

import './packages/tgui/__mocks__/setup';
