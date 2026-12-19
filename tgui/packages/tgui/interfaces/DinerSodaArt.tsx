import { classes } from 'tgui-core/react';

export type SodaTap = {
  art: number;
  id: string;
  typepath: string;
  title: string;
  color: string;
};

const labels: Record<number, string> = {
  1: 'Вода',
  2: 'Содовая',
  3: 'Лёд',
  4: 'Чай',
  5: 'Холодный чай',
  6: 'Лимон',
  7: 'Space Cola',
  9: 'Лимон-лайм',
  10: 'Дынная',
  13: 'Mountain Wind',
  17: 'Виски с колой',
  22: 'Кофе',
  23: 'Сливки',
  24: 'Гренадин',
  25: 'Лайм',
  26: 'Ментол',
  27: 'Апельсин',
  28: 'Ананас',
  29: 'Сахар',
  30: 'Томат',
  31: 'Майндбрейкер',
  32: 'Тиризен',
  33: 'Тоник',
};

// Preserve deliberately altered names from the dispenser, e.g. hallucinations.
export function tapLabel(tap: SodaTap) {
  return tap.title === tap.id ? (labels[tap.art] ?? tap.title) : tap.title;
}

const paths = [
  'M5 5h14l-2 17H7zm2-4h10v2H7zm2 10h3l3-4-1 5h3l-6 7 1-6H9z',
  'M12 6a8 8 0 1 1-1 0Q5 6 5 1q7 0 7 5M3 4H1m11 1Q13 0 20 1Q18 6 12 5',
  'M2 7h15v2h4q4 7-5 8l-1 3H5zm15 4v4q4-1 3-4zM7 1h2l1 4H8zm5 0h2l1 4h-2z',
  'M12 1L0 22h24zm-1 6h2v8h-2zm0 10h2v2h-2z',
  'M1 3q5-2 10 1v18q-5-3-10-1zm12 1q5-3 10-1v18q-5-2-10 1z',
  'M12 2L1 15h22zM2 18h20v4H2z',
  'M12 1Q3 12 5 17a7.5 7.5 0 0 0 14 0Q21 12 12 1m-4 14q0 4 5 5-6 1-5-5',
  'M1 1h18l4 4v18H1zm5 1v7h11V2zm0 12v7h12v-7z',
];

export function SodaGlyph({ index }: { index: number }) {
  return (
    <svg aria-hidden="true" viewBox="0 0 24 24">
      <path fillRule="evenodd" d={paths[index]} />
    </svg>
  );
}

// The atlas follows the DMI state order. Art IDs are 1-based, with 0 for no icon.
const columns = 14;
const rows = 10;

export function SodaIcon(props: { art: number; className?: string }) {
  const { art, className } = props;
  if (art < 1 || art > columns * rows) return null;
  const x = (((art - 1) % columns) / (columns - 1)) * 100;
  const y = (Math.floor((art - 1) / columns) / (rows - 1)) * 100;
  return (
    <i
      className={classes(['drinkIcon', className])}
      aria-hidden="true"
      style={{
        backgroundSize: `${columns * 100}% ${rows * 100}%`,
        backgroundPosition: `${x}% ${y}%`,
      }}
    />
  );
}
