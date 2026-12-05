import type { CSSProperties } from 'react';
import type { BooleanLike } from 'tgui-core/react';

import { type BlockType, priceRows, type SiteBlock } from './BlockData';
import { formattedGrid, formattedLines } from './RichText';
import { RichTextView } from './RichTextView';

export { blockLabels, type BlockType, priceRows, type SiteBlock } from './BlockData';

export type SiteInfo = {
  id: number;
  address: string;
  title: string;
  category: string;
  owner: string;
  published: BooleanLike;
  revision: number;
};

export type SitePage = SiteInfo & { blocks: SiteBlock[] };

const wrapping: CSSProperties = {
  minWidth: 0,
  overflowWrap: 'anywhere',
  wordBreak: 'break-word',
};

const heading: CSSProperties = {
  ...wrapping,
  margin: 0,
  padding: 0,
  whiteSpace: 'pre-wrap',
  lineHeight: 1.25,
};

const metadata: CSSProperties = {
  ...wrapping,
  color: 'var(--color-label, currentColor)',
  fontSize: '0.85em',
  fontWeight: 400,
  lineHeight: 1.4,
};

export function SiteView(props: {
  title: string;
  category: string;
  owner: string;
  blocks: SiteBlock[];
  display?: { opacity: number; textScale: number };
}) {
  const { title, category, owner, blocks, display } = props;
  const surface = display?.opacity ? `hsl(from var(--color-base) h s l / ${display.opacity / 100})` : undefined;
  return (
    <article
      style={{
        ...wrapping,
        width: '100%',
        boxSizing: 'border-box',
        padding: '0.85rem 1rem 1rem',
        backgroundColor: 'var(--color-section, transparent)',
        // Only the background layer is tinted; text and child blocks stay opaque.
        backgroundImage: surface ? `linear-gradient(${surface}, ${surface})` : undefined,
        fontSize: display ? `${1.1 * display.textScale}em` : '1.1em',
        fontWeight: 400,
        lineHeight: 1.5,
      }}>
      <header style={{ marginBottom: '1.05em' }}>
        <h1 style={{ ...heading, fontSize: '1.7em', fontWeight: 700 }}>
          {title || 'Без названия'}
        </h1>
        <div style={{ ...metadata, marginTop: '0.35em' }}>
          {category} · {owner}
        </div>
      </header>
      <SiteContent blocks={blocks} />
    </article>
  );
}

function PriceTable(props: { block: SiteBlock }) {
  const rows = formattedGrid(props.block).filter(
    (row) => row[0].text.trim() || row[1].text.trim(),
  );
  if (!rows.length) {
    return null;
  }
  const cell: CSSProperties = {
    ...wrapping,
    padding: '0.3em 0.45em',
    verticalAlign: 'top',
    whiteSpace: 'pre-wrap',
  };
  const rowRule: CSSProperties = {
    borderBottom: '1px solid var(--color-border, var(--color-text-translucent, currentColor))',
    borderBottomColor: 'color-mix(in srgb, currentColor 18%, transparent)',
  };
  return (
    <table
      style={{
        width: '100%',
        maxWidth: '100%',
        tableLayout: 'fixed',
        borderCollapse: 'collapse',
        font: 'inherit',
      }}>
      <colgroup>
        <col style={{ width: '70%' }} />
        <col style={{ width: '30%' }} />
      </colgroup>
      <thead>
        <tr style={rowRule}>
          <th scope="col" style={{ ...cell, ...metadata, textAlign: 'left' }}>
            Позиция
          </th>
          <th scope="col" style={{ ...cell, ...metadata, textAlign: 'right' }}>
            Цена
          </th>
        </tr>
      </thead>
      <tbody>
        {rows.map((row, i) => (
          <tr
            key={i}
            style={{
              ...(i < rows.length - 1 ? rowRule : {}),
              backgroundColor: i % 2 === 0
                ? 'var(--candystripe-odd, transparent)'
                : undefined,
            }}>
            <td style={{ ...cell, textAlign: 'left' }}><RichTextView text={row[0].text} format={row[0].format} /></td>
            <td style={{ ...cell, textAlign: 'right', fontVariantNumeric: 'tabular-nums' }}>
              <RichTextView text={row[1].text} format={row[1].format} />
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

function DataTable(props: { block: SiteBlock }) {
  const { block } = props;
  const [headers, ...rows] = formattedGrid(block);
  const cell: CSSProperties = {
    ...wrapping,
    padding: '0.3em 0.4em',
    verticalAlign: 'top',
    whiteSpace: 'pre-wrap',
    textAlign: 'left',
  };
  const rule: CSSProperties = {
    borderBottom: '1px solid var(--color-border, var(--color-text-translucent, currentColor))',
    borderBottomColor: 'color-mix(in srgb, currentColor 18%, transparent)',
  };
  return (
    <table style={{ width: '100%', maxWidth: '100%', tableLayout: 'fixed', borderCollapse: 'collapse', font: 'inherit' }}>
      {block.header !== 'hide' && (
        <thead><tr style={rule}>
          {headers.map((value, i) => <th key={i} scope="col" style={{ ...cell, ...metadata }}><RichTextView text={value.text} format={value.format} /></th>)}
        </tr></thead>
      )}
      <tbody>
        {rows.map((row, i) => (
          <tr key={i} style={{ ...(i < rows.length - 1 ? rule : {}), backgroundColor: i % 2 === 0 ? 'var(--candystripe-odd, transparent)' : undefined }}>
            {row.map((value, j) => <td key={j} style={cell}><RichTextView text={value.text} format={value.format} /></td>)}
          </tr>
        ))}
      </tbody>
    </table>
  );
}

function isHeading(type: BlockType) {
  return type === 'h1' || type === 'h2';
}

function BlockContent(props: { block: SiteBlock }) {
  const { block } = props;
  switch (block.type) {
    case 'h1':
      return (
        <h2 style={{ ...heading, fontSize: '1.4em', fontWeight: 700, textAlign: block.align || 'left' }}>
          <RichTextView text={block.text} format={block.format} />
        </h2>
      );
    case 'h2':
      return (
        <h3 style={{ ...heading, fontSize: '1.2em', fontWeight: 600, textAlign: block.align || 'left' }}>
          <RichTextView text={block.text} format={block.format} />
        </h3>
      );
    case 'p':
      return (
        <p style={{ ...wrapping, margin: 0, whiteSpace: 'pre-wrap', textAlign: block.align || 'left' }}>
          <RichTextView text={block.text} format={block.format} />
        </p>
      );
    case 'list': {
      const List = block.listStyle === 'number' ? 'ol' : 'ul';
      return (
        <List style={{ margin: 0, padding: List === 'ol' ? '0 0 0 1.5em' : '0 0 0 1.25em', listStyleType: List === 'ol' ? 'decimal' : 'disc' }}>
          {formattedLines(block).filter((line) => line.text.trim()).map((line, i) => (
            <li key={i} style={{ ...wrapping, margin: '0.04em 0', whiteSpace: 'pre-wrap' }}>
              <RichTextView text={line.text} format={line.format} />
            </li>
          ))}
        </List>
      );
    }
    case 'hr':
      return (
        <div
          role="separator"
          style={{ height: '1px', backgroundColor: 'currentColor', opacity: 0.24, margin: '0.15em 0' }}
        />
      );
    case 'price':
      return <PriceTable block={block} />;
    case 'table':
      return <DataTable block={block} />;
    case 'info': {
      const variant = block.variant || 'info';
      const color = { info: 'var(--color-primary, currentColor)', success: 'var(--color-good, currentColor)', warning: 'var(--color-average, currentColor)', important: 'var(--color-bad, currentColor)' }[variant];
      return (
        <aside style={{ ...wrapping, borderLeft: `3px solid ${color}`, padding: '0.5em 0.75em', backgroundColor: 'var(--color-section, transparent)' }}>
          {!!block.infoTitle?.trim() && <div style={{ ...metadata, color, fontWeight: 600 }}>{block.infoTitle}</div>}
          <div style={{ whiteSpace: 'pre-wrap', textAlign: block.align || 'left' }}><RichTextView text={block.text} format={block.format} /></div>
        </aside>
      );
    }
    case 'quote':
      return (
        <blockquote style={{ ...wrapping, margin: 0, borderLeft: '2px solid var(--color-label, currentColor)', padding: '0.15em 0.8em', textAlign: block.align || 'left' }}>
          <div style={{ whiteSpace: 'pre-wrap', fontStyle: 'italic' }}><RichTextView text={block.text} format={block.format} /></div>
          {!!block.author?.trim() && <div style={{ ...metadata, marginTop: '0.35em' }}>— {block.author}</div>}
        </blockquote>
      );
    case 'spacer':
      return <div aria-hidden="true" style={{ height: { small: '0.5em', medium: '1em', large: '2em' }[block.spacing || 'medium'] }} />;
    default:
      return null;
  }
}

function SiteContent(props: { blocks: SiteBlock[] }) {
  const blocks = props.blocks.filter((block) =>
    block.type === 'hr' || block.type === 'spacer' || (block.type === 'info' && block.infoTitle?.trim()) || (block.type === 'price'
      ? priceRows(block.text).some((row) => row.name.trim() || row.price.trim())
      : block.text.trim()),
  );
  if (!blocks.length) {
    return <div style={metadata}>На этой странице пока нет содержимого.</div>;
  }
  return (
    <div style={{ display: 'flex', flexDirection: 'column', minWidth: 0 }}>
      {blocks.map((block, index) => {
        const previous = blocks[index - 1];
        const marginTop = !previous || block.type === 'spacer' || previous.type === 'spacer' ? 0
          : isHeading(previous.type) ? '0.35em'
          : isHeading(block.type) ? '1.1em'
          : block.type === 'hr' || previous.type === 'hr' ? '0.55em'
          : '0.6em';
        return (
          <div key={index} style={{ ...wrapping, marginTop }}>
            <BlockContent block={block} />
          </div>
        );
      })}
    </div>
  );
}
