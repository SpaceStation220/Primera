import type { FlyerData } from './shared';

export function FlyerAd({ data }: { data: FlyerData }) {
  const available = !!data.phone_available && !!data.phone_number;
  return (
    <aside className="Diner__flyer" data-online={available}>
      <div className="Diner__flyerPoster">
        <div className="Diner__flyerScene" aria-hidden="true">
          <div className="Diner__flyerPhone">
            <svg viewBox="0 0 80 64" shapeRendering="crispEdges">
              <path
                fill="#0c2332"
                d="M18 55h48v1h6v1h4v3h-5v1h-9v1H22v-1h-9v-1H8v-3h4v-1h6z"
              />
              <path
                fill="#182737"
                d="M13 21h5v9h-5v3h-2v2h2v3h-2v2h2v3h-2v3h9v5H9v-2H6v-3H4v-4h2v-2H4v-3h2v-2H4v-3h2v-3h3v-2h4z"
              />
              <path
                fill="#477080"
                d="M14 24h2v5h-3v2H9v2H6v-3h4v-2h4zM6 35h4v-1h1v2h-1v1H6zM6 40h4v-1h1v2h-1v1H6zM6 45h4v-1h1v2h-1v1h8v2H9v-1H6z"
              />
              <path
                fill="#a2c9c2"
                d="M7 30h2v2H7zM6 35h3v1H6zM6 40h3v1H6zM6 45h3v1H6zM11 47h2v1h-2z"
              />
              <path
                fill="#151f32"
                d="M23 22h38v4h2v6h2v5h2v4h2v4h2v4h1v7h-3v2H15v-2h-3v-7h1v-4h2v-4h2v-4h2v-5h2v-6h2z"
              />
              <path
                fill="#57223d"
                d="M24 23h36v4h2v6h2v5h2v5h2v4h2v7H14v-7h2v-4h2v-5h2v-5h2v-6h2z"
              />
              <path
                fill="#a42c44"
                d="M25 25h34v3h2v5h2v5h2v5h2v4h2v4H15v-4h2v-4h2v-5h2v-5h2v-5h2z"
              />
              <path
                fill="#ec423c"
                d="M26 26h32v3h2v5h2v5h2v5h2v4H18v-4h2v-5h2v-5h2v-5h2z"
              />
              <path
                fill="#ff7345"
                d="M26 27h27v2H31v2h-4v3h-2v5h-2v6h-4v-3h2v-5h2v-5h2v-3h1zM17 47h43v1H17z"
              />
              <path
                fill="#ffc375"
                d="M25 29h6v1h-4v3h-2v4h-2v-5h2zM21 39h2v2h-2zM18 47h11v1H18z"
              />
              <path fill="#fff2bb" d="M25 30h2v2h-2zM23 34h1v2h-1z" />
              <path fill="#70213e" d="M23 23h38v3H23z" />
              <path fill="#f98350" d="M31 24h22v1H31z" />
              <path fill="#305461" d="M15 52h54v3H15zM20 55h44v1H20z" />
              <path fill="#82b6b9" d="M15 52h54v2H15z" />
              <path fill="#ffe1a6" d="M18 52h44v1H18z" />
              <path fill="#fff5cb" d="M18 52h12v2H18zM33 52h3v2h-3z" />
              <path
                fill="#922e43"
                d="M21 37h42v2H21zM20 40h44v2H20zM19 43h46v2H19z"
              />
              <path
                fill="#ffd691"
                d="M21 36h42v2H21zM20 39h44v2H20zM19 42h46v2H19z"
              />
              <path
                fill="#fff5c8"
                d="M21 36h5v1h-5zM20 39h5v1h-5zM19 42h5v1h-5z"
              />
              <path
                fill="#862342"
                d="M35 28h14v1h4v2h3v2h2v3h1v8h-2v3h-3v2h-4v2H34v-2h-4v-2h-3v-3h-2v-8h1v-3h2v-2h3v-2h4z"
              />
              <path
                fill="#431f36"
                d="M36 27h12v1h4v2h3v2h2v3h1v7h-1v3h-2v2h-3v2h-5v1H37v-1h-5v-2h-3v-2h-2v-3h-1v-7h1v-3h2v-2h3v-2h4z"
              />
              <path
                fill="#bd6555"
                d="M36 28h12v1h4v2h3v2h1v3h1v5h-1v3h-2v2h-3v1h-4v1H37v-1h-4v-1h-3v-2h-2v-3h-1v-5h1v-3h1v-2h3v-2h4z"
              />
              <path
                fill="#ffcf83"
                d="M36 28h12v1h4v2h2v2h2v3h1v4h-1v2h-2v2h-3v1h-4v1H37v-1h-4v-1h-3v-2h-2v-2h-1v-4h1v-3h2v-2h2v-2h4z"
              />
              <path
                fill="#fff2bd"
                d="M36 28h12v1h4v1H35v1h-3v2h-2v3h-2v-3h2v-2h2v-2h4zM27 36h1v3h-1zM36 44h9v1h-9z"
              />
              <path
                fill="#633046"
                d="M40 30h4v2h-4zM46 31h4v2h-4zM51 34h3v2h-3zM51 38h3v2h-3zM46 41h4v2h-4zM40 42h4v2h-4zM34 41h4v2h-4zM30 38h3v2h-3zM30 34h3v2h-3zM34 31h4v2h-4z"
              />
              <path
                fill="#291e35"
                d="M40 30h3v1h-3zM46 31h3v1h-3zM51 34h2v1h-2zM51 38h2v1h-2zM46 41h3v1h-3zM40 42h3v1h-3zM34 41h3v1h-3zM30 38h2v1h-2zM30 34h2v1h-2zM34 31h3v1h-3z"
              />
              <path
                fill="#67283f"
                d="M38 33h8v1h2v1h1v4h-1v1h-2v1h-8v-1h-2v-1h-1v-4h1v-1h2z"
              />
              <path fill="#f48a85" d="M38 34h8v1h2v4h-2v1h-8v-1h-2v-4h2z" />
              <path fill="#ffd7a3" d="M38 34h7v1h-7zM36 35h2v2h-2z" />
              <path fill="#76213b" d="M39 36h2v3h-2zM43 36h2v3h-2z" />
              <path fill="#354054" d="M52 41h2v2h3v2h-4v-1h-2v-3z" />
              <path fill="#f9edbd" d="M51 41h2v1h2v1h-3v-1h-1z" />
              <g className="Diner__flyerHandset">
                <path
                  fill="#271c32"
                  d="M32 6h20v1h6v1h5v2h4v2h3v3h2v4h1v6h-2v2H55v-2h-2v-7h-4v-1H35v1h-4v7h-2v2H13v-2h-2v-6h1v-4h2v-3h3v-2h4V8h5V7h6z"
                />
                <path
                  fill="#26323d"
                  d="M32 8h20v1h6v1h5v2h4v2h2v2h1v4h1v5H55v-8h-4v-2H33v2h-4v8H13v-5h1v-4h1v-2h2v-2h4v-2h5V9h6z"
                />
                <path
                  fill="#3b4a57"
                  d="M32 7h20v1h6v1h4v2h3v2h2v2h2v6H56v-6h-4v-2H32v2h-4v6H15v-6h2v-2h2v-2h3V9h4V8h6z"
                />
                <path
                  fill="#65717f"
                  d="M32 7h20v1h6v1h4v2h3v2h2v4h-3v-3h-4v-2h-8v-1H32v1h-5v2h-3v2h-2v3h-7v-4h2v-2h2v-2h3V9h4V8h6z"
                />
                <path
                  fill="#889ba3"
                  d="M31 8h22v1h5v1H30v1h-5v2h-4v2h-2v3h-3v-3h2v-2h2v-2h3V9h8zM61 11h2v1h-2z"
                />
                <path
                  fill="#c4c9c5"
                  d="M31 8h15v1H31zM48 8h3v1h-3zM23 10h6v1h-6zM19 13h3v2h-3zM17 16h2v1h-2zM16 20h6v1h-6zM58 12h2v1h-2z"
                />
                <path fill="#111e2a" d="M13 21h16v1H13zM55 21h16v1H55z" />
                <path fill="#66767e" d="M14 22h14v1H14zM56 22h14v1H56z" />
                <path fill="#acb7ac" d="M15 22h7v1h-7zM57 22h6v1h-6z" />
              </g>
              <path
                className="Diner__flyerRays"
                fill="#ffe091"
                d="M1 15h6v2H1zM3 8h3v2H3zM6 10h3v2H6zM11 3h2v5h-2zM73 5h2v5h-2zM77 12h3v2h-3zM74 14h3v2h-3z"
              />
            </svg>
          </div>
        </div>
        <div className="Diner__flyerSlogan">
          {available ? 'Звони!' : 'Нет связи'}
        </div>
        <div className="Diner__flyerNumber">{data.phone_number || '—'}</div>
        <strong className="Diner__flyerName">
          {data.phone_name || 'Хряк Форсаж'}
        </strong>
      </div>
    </aside>
  );
}
