import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { login as loginApi } from '../api/auth';
import { useAuth } from '../context/AuthContext';
import ThemeToggle from '../components/ThemeToggle';

const demoAccounts = [
  { role: 'Admin', email: 'admin@dida.com' },
  { role: 'Operator', email: 'operator@dida.com' },
  { role: 'Authority', email: 'authority@dida.com' },
];

const BusMark = ({ className = 'h-5 w-5' }) => (
  <svg viewBox="0 0 24 24" fill="none" className={className} aria-hidden="true">
    <rect x="3.5" y="4" width="17" height="14" rx="3" stroke="currentColor" strokeWidth="1.6" />
    <path d="M3.5 10.5h17" stroke="currentColor" strokeWidth="1.6" />
    <circle cx="8" cy="15" r="1.4" fill="currentColor" />
    <circle cx="16" cy="15" r="1.4" fill="currentColor" />
    <path d="M7 4V2.5M17 4V2.5" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" />
  </svg>
);

const TransitArt = () => (
  <svg
    viewBox="0 0 560 340"
    fill="none"
    className="w-full"
    aria-hidden="true"
  >
    <defs>
      <linearGradient id="busBody" x1="300" y1="168" x2="300" y2="280" gradientUnits="userSpaceOnUse">
        <stop stopColor="#FFFFFF" />
        <stop offset="1" stopColor="#E7F8EF" />
      </linearGradient>
      <clipPath id="busClip">
        <rect x="165" y="168" width="270" height="112" rx="20" />
      </clipPath>
    </defs>

    {/* Ambient shapes */}
    <circle cx="452" cy="74" r="118" fill="white" opacity="0.06" />
    <circle cx="86" cy="272" r="86" fill="white" opacity="0.05" />

    {/* Route line */}
    <path
      d="M0 300C86 300 118 280 188 280C258 280 276 312 348 308C420 304 452 272 512 276C534 277 548 282 560 286"
      stroke="#6EE7B7"
      strokeWidth="2.5"
      strokeDasharray="1 11"
      strokeLinecap="round"
      opacity="0.75"
    />
    <circle cx="58" cy="298" r="8" stroke="#A7F3D0" strokeWidth="2" opacity="0.9" />
    <circle cx="58" cy="298" r="2.5" fill="#A7F3D0" />
    <circle cx="508" cy="276" r="8" stroke="#A7F3D0" strokeWidth="2" opacity="0.9" />
    <circle cx="508" cy="276" r="2.5" fill="#A7F3D0" />

    {/* NFC waves */}
    <path d="M286 146C294 137 306 137 314 146" stroke="#A7F3D0" strokeWidth="3.5" strokeLinecap="round" />
    <path d="M274 133C291 114 309 114 326 133" stroke="#A7F3D0" strokeWidth="3.5" strokeLinecap="round" opacity="0.8" />
    <path d="M262 120C288 91 314 91 338 120" stroke="#A7F3D0" strokeWidth="3.5" strokeLinecap="round" opacity="0.55" />

    {/* Bus shadow */}
    <ellipse cx="300" cy="304" rx="158" ry="11" fill="#052E1F" opacity="0.4" />

    {/* Bus body */}
    <rect x="165" y="168" width="270" height="112" rx="20" fill="url(#busBody)" />

    {/* Green skirt */}
    <g clipPath="url(#busClip)">
      <rect x="165" y="238" width="270" height="46" fill="#0B5D3B" />
      <rect x="186" y="254" width="26" height="6" rx="3" fill="white" opacity="0.85" />
      <rect x="220" y="254" width="12" height="6" rx="3" fill="white" opacity="0.45" />
      <rect x="240" y="254" width="6" height="6" rx="3" fill="#A7F3D0" opacity="0.7" />
    </g>

    {/* Windows */}
    <rect x="184" y="184" width="50" height="40" rx="7" fill="#0B5D3B" opacity="0.9" />
    <rect x="244" y="184" width="50" height="40" rx="7" fill="#0B5D3B" opacity="0.9" />
    <rect x="304" y="184" width="50" height="40" rx="7" fill="#0B5D3B" opacity="0.9" />
    <path d="M190 190h20" stroke="#A7F3D0" strokeWidth="2" strokeLinecap="round" opacity="0.55" />
    <path d="M250 190h20" stroke="#A7F3D0" strokeWidth="2" strokeLinecap="round" opacity="0.55" />
    <path d="M310 190h20" stroke="#A7F3D0" strokeWidth="2" strokeLinecap="round" opacity="0.55" />

    {/* Door and windshield */}
    <rect x="366" y="184" width="26" height="68" rx="6" fill="#0B5D3B" opacity="0.9" />
    <path d="M379 188v60" stroke="#A7F3D0" strokeWidth="1.5" opacity="0.4" />
    <path d="M402 184h16C425 184 431 190 431 197V224H402V184Z" fill="#0B5D3B" opacity="0.9" />

    {/* Headlight and mirror */}
    <rect x="425" y="246" width="8" height="11" rx="4" fill="#FDE68A" />
    <path d="M437 251L478 242V264L437 256Z" fill="#FDE68A" opacity="0.16" />
    <path d="M431 178h8" stroke="#A7F3D0" strokeWidth="2.5" strokeLinecap="round" opacity="0.8" />

    {/* Wheels */}
    <circle cx="222" cy="282" r="23" fill="#052E1F" />
    <circle cx="222" cy="282" r="9" fill="#A7F3D0" />
    <circle cx="222" cy="282" r="3.5" fill="#0B5D3B" />
    <circle cx="382" cy="282" r="23" fill="#052E1F" />
    <circle cx="382" cy="282" r="9" fill="#A7F3D0" />
    <circle cx="382" cy="282" r="3.5" fill="#0B5D3B" />

    {/* Sparkles */}
    <path d="M92 92L96 104L108 108L96 112L92 124L88 112L76 108L88 104L92 92Z" fill="#A7F3D0" opacity="0.8" />
    <path d="M482 126L484.5 133L491.5 135.5L484.5 138L482 145L479.5 138L472.5 135.5L479.5 133L482 126Z" fill="#A7F3D0" opacity="0.6" />
    <path d="M518 190L520 196L526 198L520 200L518 206L516 200L510 198L516 196L518 190Z" fill="white" opacity="0.5" />
    <circle cx="140" cy="160" r="3" fill="#A7F3D0" opacity="0.5" />
    <circle cx="454" cy="168" r="2.5" fill="#A7F3D0" opacity="0.4" />
  </svg>
);

const Login = () => {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);
  const { login } = useAuth();
  const navigate = useNavigate();

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setLoading(true);

    try {
      const response = await loginApi(email, password);
      if (response.success) {
        login(response.data.user, response.data.token);

        // Redirect based on role
        switch (response.data.user.role) {
          case 'admin':
            navigate('/admin');
            break;
          case 'bus_operator':
            navigate('/operator');
            break;
          case 'transport_authority':
            navigate('/authority');
            break;
          default:
            navigate('/login');
        }
      } else {
        setError(response.message || 'Login failed');
      }
    } catch (err) {
      setError(err.response?.data?.message || 'An error occurred during login');
    } finally {
      setLoading(false);
    }
  };

  const fillDemo = (account) => {
    setEmail(account.email);
    setPassword('password123');
    setError('');
  };

  return (
    <div className="flex min-h-screen flex-col bg-app text-ink md:grid md:grid-cols-2">
      {/* Left: sign-in form */}
      <div className="relative order-2 flex flex-1 items-center justify-center bg-surface px-6 py-10 md:order-2 md:border-l md:border-line md:px-8 md:py-8 lg:px-16 lg:py-12">
        <div className="absolute right-4 top-4 sm:right-6 sm:top-6 md:right-8 md:top-8 lg:right-16 lg:top-12">
          <ThemeToggle />
        </div>
        <div className="w-full max-w-md">
          <div className="mb-8">
            <p className="text-xs font-semibold uppercase tracking-[0.22em] text-primary/70 dark:text-accent">
              Operations Console
            </p>
            <h1 className="mt-3 text-3xl font-bold tracking-tight text-ink sm:text-4xl">
              Welcome back
            </h1>
            <p className="mt-2 text-muted">
              Sign in to manage buses, fares, and city transit.
            </p>
          </div>

          {error && (
            <div className="mb-5 rounded-xl border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700 dark:border-red-900/60 dark:bg-red-950/40 dark:text-red-300">
              {error}
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label htmlFor="email" className="mb-2 block text-sm font-semibold text-ink">
                Email address
              </label>
              <input
                type="email"
                id="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                autoComplete="email"
                placeholder="you@dida.com"
                className="w-full rounded-xl border border-line bg-surface px-4 py-2.5 text-ink shadow-sm outline-none transition placeholder:text-faint focus:border-primary focus:ring-4 focus:ring-primary/10"
                required
              />
            </div>

            <div>
              <label htmlFor="password" className="mb-2 block text-sm font-semibold text-ink">
                Password
              </label>
              <input
                type="password"
                id="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                autoComplete="current-password"
                placeholder="••••••••"
                className="w-full rounded-xl border border-line bg-surface px-4 py-2.5 text-ink shadow-sm outline-none transition placeholder:text-faint focus:border-primary focus:ring-4 focus:ring-primary/10"
                required
              />
            </div>

            <button
              type="submit"
              disabled={loading}
              className="group flex w-full items-center justify-center gap-2 rounded-xl bg-primary px-4 py-3 font-semibold text-white shadow-lg shadow-primary/20 transition hover:bg-primary-hover disabled:cursor-not-allowed disabled:bg-surface-3 disabled:text-muted disabled:shadow-none"
            >
              {loading ? 'Signing in...' : 'Sign In'}
              {!loading && (
                <span aria-hidden="true" className="transition-transform group-hover:translate-x-1">
                  →
                </span>
              )}
            </button>
          </form>

          <div className="mt-6 rounded-2xl border border-line bg-surface-2 p-4">
            <p className="text-xs font-semibold uppercase tracking-wider text-muted">
              Demo accounts — click to fill
            </p>
            <div className="mt-3 space-y-1">
              {demoAccounts.map((account) => (
                <button
                  key={account.email}
                  type="button"
                  onClick={() => fillDemo(account)}
                  className="flex w-full items-center justify-between gap-3 rounded-lg px-3 py-2 text-left text-sm transition hover:bg-surface hover:shadow-sm"
                >
                  <span className="font-medium text-ink">{account.role}</span>
                  <span className="truncate text-muted">{account.email}</span>
                </button>
              ))}
            </div>
            <p className="mt-2 px-3 text-xs text-faint">
              Password for all demo accounts: <span className="font-mono">password123</span>
            </p>
          </div>
        </div>
      </div>

      {/* Right: brand panel */}
      <aside className="relative order-1 flex flex-col justify-between overflow-hidden bg-primary px-6 py-10 text-white md:order-1 md:px-8 md:py-10 lg:px-12 lg:py-12 xl:px-16">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 opacity-[0.08]"
          style={{
            backgroundImage:
              'linear-gradient(#ffffff 1px, transparent 1px), linear-gradient(90deg, #ffffff 1px, transparent 1px)',
            backgroundSize: '44px 44px',
          }}
        />
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -right-24 -top-24 h-80 w-80 rounded-full bg-white/10 blur-3xl"
        />
        <div
          aria-hidden="true"
          className="pointer-events-none absolute -bottom-32 -left-20 h-96 w-96 rounded-full bg-emerald-300/10 blur-3xl"
        />

        <div className="relative flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-white/10 ring-1 ring-white/20">
            <BusMark />
          </div>
          <div>
            <p className="font-semibold tracking-tight">DiDa Transit</p>
            <p className="text-[11px] uppercase tracking-[0.18em] text-emerald-100/70">
              City mobility platform
            </p>
          </div>
        </div>

        <div className="relative mt-8 md:mt-6 lg:mt-0">
          <p className="text-xs font-semibold uppercase tracking-[0.24em] text-emerald-200/80">
            One city. One tap.
          </p>
          <h2 className="mt-4 text-4xl font-bold tracking-tight lg:text-5xl">DiDa Transit</h2>
          <p className="mt-4 max-w-md text-base leading-relaxed text-emerald-50/85">
            A single NFC tap pays the fare, tracks the bus, and keeps passengers, drivers,
            operators, and the city moving together.
          </p>

          <div className="mx-auto mt-6 hidden w-full max-w-sm sm:block md:mt-8 md:max-w-md lg:max-w-lg">
            <TransitArt />
          </div>
        </div>

        <div className="relative mt-8 hidden items-center gap-3 text-[11px] uppercase tracking-[0.2em] text-emerald-100/60 lg:flex">
          <span>Passenger</span>
          <span aria-hidden="true">·</span>
          <span>Driver</span>
          <span aria-hidden="true">·</span>
          <span>Operator</span>
          <span aria-hidden="true">·</span>
          <span>Authority</span>
        </div>
      </aside>
    </div>
  );
};

export default Login;
