import React from 'react';
import { useNavigate } from 'react-router-dom';
import { ArrowLeft } from 'lucide-react';

/**
 * Native-style sticky mobile AppBar matching Flutter's Scaffold AppBar.
 */
export default function MobileAppBar({
  title,
  showBack = true,
  onBack,
  fallbackTo = '/',
  actions = null,
  left = null,
}) {
  const navigate = useNavigate();

  const handleBack = () => {
    if (onBack) {
      onBack();
      return;
    }
    if (window.history.length > 1) {
      navigate(-1);
    } else {
      navigate(fallbackTo);
    }
  };

  return (
    <header className="sticky top-0 z-30 bg-[#090D16]/95 backdrop-blur-md border-b border-[#1E293B]/70">
      <div className="h-14 px-3 flex items-center justify-between gap-2">
        <div className="flex items-center gap-2 min-w-0 flex-1">
          {left ? (
            left
          ) : (
            <>
              {showBack && (
                <button
                  type="button"
                  onClick={handleBack}
                  aria-label="Go back"
                  className="p-2 -ml-1 rounded-xl text-slate-200 hover:text-white hover:bg-white/10 active:scale-95 transition-all shrink-0"
                >
                  <ArrowLeft className="w-5 h-5" />
                </button>
              )}
              <h1 className="font-display font-bold text-base text-white truncate">
                {title}
              </h1>
            </>
          )}
        </div>

        {actions && (
          <div className="flex items-center gap-1 shrink-0">{actions}</div>
        )}
      </div>
    </header>
  );
}
