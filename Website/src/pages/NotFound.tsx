import { Footer } from "../components/Footer";
import { Frog } from "../components/Frog";
import { Header } from "../components/Header";
import { FixedSky } from "../components/Sky";
import { content } from "../content";
import { HAS_HOME, LANGS, SKY_OF, START, pathFor, type Lang } from "../lib/site";

/** One page for both languages, because a static host knows only one. */
export function NotFound({ lang }: { lang: Lang }) {
  return (
    <div className="flex min-h-svh flex-col">
      <Header lang={lang} page="notFound" />
      <div className="hero grow">
        <div className="hero-sky">
          <FixedSky sky={SKY_OF.notFound} isStill />
        </div>
        <main className="page relative grid grow grid-cols-1 content-center gap-x-20 gap-y-14 pt-32 pb-40 md:grid-cols-2 md:pb-52">
          {LANGS.map((other) => {
            const { title, text, back } = content[other].notFound;
            const Title = other === lang ? "h1" : "h2";
            return (
              <div key={other} lang={other}>
                <Title className="text-[clamp(min(2.2rem,18vw),4.4vw,3.5rem)] leading-[1.02] tracking-[-0.045em]">
                  {title}
                </Title>
                <p className="mt-5 text-[1.15rem]">{text}</p>
                <a href={pathFor(START, other)} className="button mt-7 bg-white! text-[#0c1016]!">
                  {HAS_HOME ? back : content[other].nav.support}
                </a>
              </div>
            );
          })}
        </main>
      </div>
      <div className="sheet">
        <Frog className="on-edge left-1/2 w-[min(17rem,85vw)] -translate-x-1/2 md:w-[24rem]" />
        <Footer lang={lang} page="notFound" />
      </div>
    </div>
  );
}
