import { useState, useEffect } from 'react';

const MOBILE_BREAKPOINT_PX = 1024; // Matches Tailwind `lg` breakpoint

/**
 * Returns true whenever the viewport width is below Tailwind's `lg` breakpoint
 * so mobile phones and small tablets get the 1-to-1 mobile app experience.
 */
export default function useIsMobileViewport() {
  const [isMobile, setIsMobile] = useState(() => {
    if (typeof window === 'undefined') return false;
    return window.innerWidth < MOBILE_BREAKPOINT_PX;
  });

  useEffect(() => {
    const mq = window.matchMedia(`(max-width: ${MOBILE_BREAKPOINT_PX - 1}px)`);
    const update = () => setIsMobile(mq.matches);
    update();
    mq.addEventListener('change', update);
    return () => mq.removeEventListener('change', update);
  }, []);

  return isMobile;
}
