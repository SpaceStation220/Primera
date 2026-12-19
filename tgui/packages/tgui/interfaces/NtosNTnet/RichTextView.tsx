import { styledRuns } from './RichText';

export function RichTextView(props: { text: string; format?: string }) {
  if (!props.format) {
    return <>{props.text}</>;
  }
  return (
    <>
      {styledRuns(props.text, props.format).map((run, index) => {
        if (!run.mask) {
          return <span key={index}>{run.text}</span>;
        }
        const decoration = [run.mask & 4 ? 'underline' : '', run.mask & 8 ? 'line-through' : ''].filter(Boolean).join(' ');
        return (
          <span key={index} style={{
            fontWeight: run.mask & 1 ? 700 : undefined,
            fontStyle: run.mask & 2 ? 'italic' : undefined,
            textDecoration: decoration || undefined,
          }}>{run.text}</span>
        );
      })}
    </>
  );
}
