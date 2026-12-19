import { useEffectEvent, useLayoutEffect, useRef } from 'react';
import type { BooleanLike } from 'tgui-core/react';
import { createFountain } from './DinerSodaFountain';

export type SodaIngredient = {
  id: string;
  volume: number;
  color: string;
  art: number;
  flavors?: SodaIngredient[];
};

export type SodaScene = {
  contents: SodaIngredient[];
  glass: BooleanLike;
  cupMaterial: 'paper' | 'glass' | null;
  capacity: number;
  event_id: number;
  event_type: 'pour' | 'drain' | 'reset' | null;
  doses: SodaIngredient[];
};

export function DinerSodaScene(props: {
  scene: SodaScene;
  onActive?: (art?: number) => void;
}) {
  const { scene, onActive } = props;
  const canvas = useRef<HTMLCanvasElement>(null);
  const fountain = useRef<ReturnType<typeof createFountain> | null>(null);
  const notifyActive = useEffectEvent((art?: number) => onActive?.(art));
  useLayoutEffect(() => {
    // Match the source tiles to avoid a GPU readback on the first pour.
    const ctx = canvas.current?.getContext('2d', {
      alpha: false,
      willReadFrequently: true,
    });
    if (!ctx) return;
    const renderer = createFountain(ctx, notifyActive);
    fountain.current = renderer;
    return () => {
      renderer.dispose();
      fountain.current = null;
    };
  }, []);
  useLayoutEffect(() => {
    fountain.current?.update(scene);
  }, [scene]);

  const volume = scene.contents.reduce((total, item) => total + item.volume, 0);
  return (
    <canvas
      className="DinerSodaScene"
      ref={canvas}
      width={232}
      height={174}
      role="img"
      aria-label={
        scene.glass
          ? `В стакане ${+volume.toFixed(2)} из ${scene.capacity}`
          : 'Стакана нет'
      }
    />
  );
}
