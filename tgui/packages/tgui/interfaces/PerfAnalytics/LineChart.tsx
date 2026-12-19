import { type MouseEvent, useMemo, useState } from 'react';
import { Box, Button, Stack } from 'tgui-core/components';

import type { ChartMarker, ChartPoint, ChartSeries } from './types';

type LineChartProps = {
	title?: string;
	points: ChartPoint[];
	series: ChartSeries[];
	markers?: ChartMarker[];
	heightEm?: number;
	selectedIndex?: number | null;
	onSelectPoint?: (point: ChartPoint, index: number) => void;
};

const SVG_WIDTH = 920;
const SVG_HEIGHT = 240;
const PAD_LEFT = 54;
const PAD_RIGHT = 18;
const PAD_TOP = 18;
const PAD_BOTTOM = 28;
const PLOT_W = SVG_WIDTH - PAD_LEFT - PAD_RIGHT;
const PLOT_H = SVG_HEIGHT - PAD_TOP - PAD_BOTTOM;

export function LineChart(props: LineChartProps) {
	const {
		title,
		points,
		series,
		markers = [],
		heightEm = 18,
		selectedIndex = null,
		onSelectPoint,
	} = props;

	const [visibleMap, setVisibleMap] = useState<Record<string, boolean>>(() => {
		const initial: Record<string, boolean> = {};
		for (const s of series) {
			initial[s.key] = s.defaultVisible !== false;
		}
		return initial;
	});
	const [normalized, setNormalized] = useState<boolean>(false);
	const [hoverIndex, setHoverIndex] = useState<number | null>(null);

	const activeSeries = useMemo(
		() => series.filter((s) => visibleMap[s.key]),
		[series, visibleMap],
	);

	const { maxBySeries, globalMax } = useMemo(() => {
		const perSeries: Record<string, number> = {};
		let overall = 1;
		for (const s of activeSeries) {
			let sMax = 0;
			for (const p of points) {
				const v = p.values[s.key] ?? 0;
				if (v > sMax) {
					sMax = v;
				}
			}
			perSeries[s.key] = sMax > 0 ? sMax : 1;
			if (sMax > overall) {
				overall = sMax;
			}
		}
		return { maxBySeries: perSeries, globalMax: overall };
	}, [points, activeSeries]);

	const xScale = useMemo(() => {
		if (
			points.length <= 1 ||
			!points.every((p) => typeof p.xValue === 'number')
		) {
			return null;
		}
		let minX = points[0].xValue as number;
		let maxX = minX;
		for (let i = 1; i < points.length; i++) {
			const v = points[i].xValue as number;
			if (v < minX) {
				minX = v;
			}
			if (v > maxX) {
				maxX = v;
			}
		}
		return maxX > minX ? { minX, span: maxX - minX } : null;
	}, [points]);

	const xForIndex = (idx: number): number => {
		if (points.length <= 1) {
			return PAD_LEFT + PLOT_W / 2;
		}
		if (xScale) {
			const v = points[idx]?.xValue ?? xScale.minX;
			return PAD_LEFT + ((v - xScale.minX) / xScale.span) * PLOT_W;
		}
		return PAD_LEFT + (idx / (points.length - 1)) * PLOT_W;
	};

	const yForValue = (seriesKey: string, val: number): number => {
		const denom = normalized ? maxBySeries[seriesKey] || 1 : globalMax;
		const ratio = Math.max(0, Math.min(1, val / denom));
		return PAD_TOP + PLOT_H - ratio * PLOT_H;
	};

	const gridTicks = [0, 0.25, 0.5, 0.75, 1];

	const handleMouseMove = (event: MouseEvent<SVGSVGElement>) => {
		if (!points.length) {
			return;
		}
		const rect = event.currentTarget.getBoundingClientRect();
		if (!rect.width) {
			return;
		}
		const svgX = ((event.clientX - rect.left) / rect.width) * SVG_WIDTH;
		if (points.length === 1) {
			setHoverIndex(0);
			return;
		}
		if (xScale) {
			let bestIdx = 0;
			let bestDist = Math.abs(xForIndex(0) - svgX);
			for (let i = 1; i < points.length; i++) {
				const dist = Math.abs(xForIndex(i) - svgX);
				if (dist < bestDist) {
					bestDist = dist;
					bestIdx = i;
				}
			}
			setHoverIndex(bestIdx);
			return;
		}
		const rel = Math.max(0, Math.min(1, (svgX - PAD_LEFT) / PLOT_W));
		const nearest = Math.round(rel * (points.length - 1));
		setHoverIndex(nearest);
	};

	const handleSvgClick = () => {
		if (hoverIndex !== null && points[hoverIndex] && onSelectPoint) {
			onSelectPoint(points[hoverIndex], hoverIndex);
		}
	};

	const toggleSeries = (key: string) => {
		setVisibleMap((prev) => ({
			...prev,
			[key]: !prev[key],
		}));
	};

	const visibleMarkers = useMemo(() => {
		if (!markers.length || !points.length) {
			return [];
		}
		const maxMarkers = 24;
		const high = markers
			.filter((m) => (m.priority ?? 1) > 1)
			.sort((a, b) => a.index - b.index);
		const normal = markers
			.filter((m) => (m.priority ?? 1) <= 1)
			.sort((a, b) => a.index - b.index);

		let chosen: ChartMarker[];
		if (high.length >= maxMarkers) {
			const step = Math.ceil(high.length / maxMarkers);
			chosen = high.filter((_, idx) => idx % step === 0);
		} else {
			const remaining = maxMarkers - high.length;
			const step =
				normal.length > remaining ? Math.ceil(normal.length / remaining) : 1;
			chosen = [...high, ...normal.filter((_, idx) => idx % step === 0)].sort(
				(a, b) => a.index - b.index,
			);
		}

		let lastLabelX = -1000;
		return chosen.map((marker) => {
			const x =
				points.length <= 1
					? PAD_LEFT + PLOT_W / 2
					: xScale
						? PAD_LEFT +
							(((points[marker.index]?.xValue ?? xScale.minX) - xScale.minX) /
								xScale.span) *
								PLOT_W
						: PAD_LEFT + (marker.index / (points.length - 1)) * PLOT_W;
			const showLabel = x - lastLabelX >= 68;
			if (showLabel) {
				lastLabelX = x;
			}
			return { ...marker, x, showLabel };
		});
	}, [markers, points, xScale]);

	const hoveredPoint = hoverIndex !== null ? points[hoverIndex] : null;
	const xLabelIndices = useMemo(() => {
		if (!points.length) {
			return [];
		}
		if (xScale) {
			const indices: number[] = [0];
			let lastX = PAD_LEFT;
			for (let i = 1; i < points.length - 1; i++) {
				const x =
					PAD_LEFT +
					(((points[i].xValue ?? xScale.minX) - xScale.minX) / xScale.span) *
						PLOT_W;
				if (x - lastX >= 95 && PAD_LEFT + PLOT_W - x >= 65) {
					indices.push(i);
					lastX = x;
				}
			}
			if (points.length > 1) {
				indices.push(points.length - 1);
			}
			return indices;
		}
		if (points.length <= 8) {
			return points.map((_, idx) => idx);
		}
		const step = Math.ceil(points.length / 8);
		const indices: number[] = [];
		for (let i = 0; i < points.length; i += step) {
			indices.push(i);
		}
		if (indices[indices.length - 1] !== points.length - 1) {
			indices.push(points.length - 1);
		}
		return indices;
	}, [points, xScale]);

	return (
		<Box className="PerfAnalytics__chartWrap">
			<Stack justify="space-between" align="center" wrap mb={1}>
				<Stack.Item>
					<Stack align="center" wrap>
						{title && (
							<Stack.Item bold mr={1}>
								{title}
							</Stack.Item>
						)}
						{series.map((s) => (
							<Stack.Item key={s.key}>
								<Button
									selected={!!visibleMap[s.key]}
									onClick={() => toggleSeries(s.key)}
								>
									<span
										className="PerfAnalytics__legendSwatch"
										style={{ backgroundColor: s.colorVar }}
									/>
									{s.label}
								</Button>
							</Stack.Item>
						))}
					</Stack>
				</Stack.Item>
				<Stack.Item>
					<Button
						selected={normalized}
						tooltip="Нормировать каждую серию от 0% до 100% своего максимума"
						onClick={() => setNormalized((prev) => !prev)}
					>
						{normalized ? 'Шкала: % (0-100)' : 'Шкала: Абсолютная'}
					</Button>
				</Stack.Item>
			</Stack>

			{!points.length ? (
				<Box color="label" p={2} textAlign="center">
					Нет данных для отображения графика
				</Box>
			) : (
				<Box position="relative">
					<svg
						viewBox={`0 0 ${SVG_WIDTH} ${SVG_HEIGHT}`}
						className="PerfAnalytics__chartSvg"
						style={{ height: `${heightEm}em` }}
						onMouseMove={handleMouseMove}
						onMouseLeave={() => setHoverIndex(null)}
						onClick={handleSvgClick}
					>
						{gridTicks.map((ratio) => {
							const y = PAD_TOP + PLOT_H - ratio * PLOT_H;
							const label = normalized
								? `${Math.round(ratio * 100)}%`
								: `${Math.round(globalMax * ratio)}`;
							return (
								<g key={ratio}>
									<line
										x1={PAD_LEFT}
										y1={y}
										x2={SVG_WIDTH - PAD_RIGHT}
										y2={y}
										className="PerfAnalytics__chartGrid"
									/>
									<text
										x={PAD_LEFT - 6}
										y={y + 4}
										textAnchor="end"
										className="PerfAnalytics__chartAxisLabel"
									>
										{label}
									</text>
								</g>
							);
						})}

						{visibleMarkers.map((marker, idx) => {
							if (marker.index < 0 || marker.index >= points.length) {
								return null;
							}
							const alignEnd = marker.x > SVG_WIDTH - PAD_RIGHT - 95;
							return (
								<g key={`${marker.index}-${idx}`}>
									<line
										x1={marker.x}
										y1={PAD_TOP}
										x2={marker.x}
										y2={PAD_TOP + PLOT_H}
										className="PerfAnalytics__chartMarker"
										style={{ stroke: marker.colorVar }}
									/>
									{marker.showLabel && (
										<text
											x={alignEnd ? marker.x - 4 : marker.x + 4}
											y={PAD_TOP + 10 + (idx % 2) * 11}
											textAnchor={alignEnd ? 'end' : 'start'}
											className="PerfAnalytics__chartMarkerLabel"
											style={{ fill: marker.colorVar }}
										>
											{marker.label}
										</text>
									)}
								</g>
							);
						})}

						{activeSeries.map((s) => {
							const coords = points
								.map((p, idx) => {
									const x = xForIndex(idx).toFixed(1);
									const y = yForValue(s.key, p.values[s.key] ?? 0).toFixed(1);
									return `${x},${y}`;
								})
								.join(' ');
							return (
								<polyline
									key={s.key}
									fill="none"
									stroke={s.colorVar}
									strokeWidth={2}
									points={coords}
								/>
							);
						})}

						{selectedIndex !== null &&
							selectedIndex >= 0 &&
							selectedIndex < points.length && (
								<line
									x1={xForIndex(selectedIndex)}
									y1={PAD_TOP}
									x2={xForIndex(selectedIndex)}
									y2={PAD_TOP + PLOT_H}
									stroke="var(--color-primary)"
									strokeWidth={2}
								/>
							)}

						{hoverIndex !== null && points[hoverIndex] && (
							<g>
								<line
									x1={xForIndex(hoverIndex)}
									y1={PAD_TOP}
									x2={xForIndex(hoverIndex)}
									y2={PAD_TOP + PLOT_H}
									className="PerfAnalytics__chartCrosshair"
								/>
								{activeSeries.map((s) => (
									<circle
										key={s.key}
										cx={xForIndex(hoverIndex)}
										cy={yForValue(
											s.key,
											points[hoverIndex].values[s.key] ?? 0,
										)}
										r={4}
										fill={s.colorVar}
									/>
								))}
							</g>
						)}

						{xLabelIndices.map((idx) => (
							<text
								key={idx}
								x={xForIndex(idx)}
								y={SVG_HEIGHT - 6}
								textAnchor="middle"
								className="PerfAnalytics__chartAxisLabel"
							>
								{points[idx].xLabel}
							</text>
						))}
					</svg>

					{hoveredPoint && (
						<Box className="PerfAnalytics__tooltip">
							<Box className="PerfAnalytics__tooltipTitle">
								{hoveredPoint.xLabel}
							</Box>
							{hoveredPoint.subLabel && (
								<Box className="PerfAnalytics__tooltipSub">
									{hoveredPoint.subLabel}
								</Box>
							)}
							{activeSeries.map((s) => (
								<Box key={s.key} className="PerfAnalytics__tooltipRow">
									<Box style={{ color: s.colorVar }}>{s.label}</Box>
									<Box className="PerfAnalytics__num">
										{(hoveredPoint.values[s.key] ?? 0).toFixed(2)}
										{s.unit ? ` ${s.unit}` : ''}
									</Box>
								</Box>
							))}
							{onSelectPoint && (
								<Box mt={0.5} color="label" fontSize="0.85em">
									Клик — открыть детали
								</Box>
							)}
						</Box>
					)}
				</Box>
			)}
		</Box>
	);
}
