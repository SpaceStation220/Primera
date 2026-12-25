import { marked } from 'marked';
import { Box } from 'tgui-core/components';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import { sanitizeText } from '../sanitize';

type MarkdownViewerData = {
  title: string;
  content: string;
  author: string;
};

export const MarkdownViewer = (_: any) => {
  const { data } = useBackend<MarkdownViewerData>();
  return (
    <Window theme="paper" title={data.title} width={420} height={500}>
      <Window.Content scrollable backgroundColor={'#FFFFFF'}>
        <MarkdownRenderer content={data.content} />
      </Window.Content>
    </Window>
  );
};

type MarkdownRendererProps = {
  content: string;
  sanitize?: boolean;
};

export const MarkdownRenderer = (props: MarkdownRendererProps) => {
  const { content, sanitize = true } = props;
  const rendered = marked(content, { async: false });
  const output = sanitize ? sanitizeText(rendered, false) : rendered;

  return <Box dangerouslySetInnerHTML={{ __html: output }} />;
};
